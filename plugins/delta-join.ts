import { spawn } from "node:child_process"
import { createInterface } from "node:readline"

// A prompt "/delta-join <thread> <build folder> <task>" makes the session work in that Delta thread's own copy.
// A prompt hook, not a slash command: `opencode run` sends its message as plain text and never runs slash commands.
const JOIN = /^"?\/delta-join\s+(\S+)\s+(\S+)\s+([\s\S]+?)"?$/

// Checkout folder -> the build folder its shell commands must use. On globalThis: opencode loads this file once per folder,
// and the copy that joins is not the one that sees the checkout's shell commands.
const buildDirs: Map<string, string> = ((globalThis as any).deltaJoinBuildDirs ??= new Map())
const joined: Set<string> = ((globalThis as any).deltaJoinSessions ??= new Set())

// Keeps the thread's files on disk for as long as the process runs.
async function mountThread(thread: string, owner: string) {
  const child = spawn("delta", ["--json", "thread", "mount", thread, "--owner", owner], {
    stdio: ["ignore", "pipe", "ignore"],
  })
  const exited = new Promise<void>((done) => {
    child.once("exit", () => done())
    child.once("error", () => done())
  })
  const firstLine = new Promise<string>((done) => createInterface({ input: child.stdout }).once("line", done))
  const line = await Promise.race([firstLine, exited])
  // On an error Delta prints JSON over several lines, so its first line alone doesn't parse.
  const directory = line?.endsWith("}") ? JSON.parse(line).worktrees?.[0]?.directory : undefined
  if (!directory) {
    child.kill("SIGTERM")
    throw new Error(`delta-join: could not mount thread ${thread}`)
  }
  return { directory: directory as string, exited, release: () => child.kill("SIGTERM") }
}

// The move to the checkout is a short turn of its own: only an end after our message was delivered is the end of the task.
async function taskEnd(ctx: any, sessionID: string, messageID: string) {
  let delivered = false
  // No `types` filter in subscribe(): opencode 2.0.22 ignores it and sends every event.
  for await (const { type, data } of ctx.event.subscribe()) {
    if (data?.sessionID !== sessionID) continue
    if (type === "session.inbox.delivered" && data.inboxID === messageID) delivered = true
    if (delivered && /^session\.execution\.(succeeded|failed|interrupted)$/.test(type)) return
  }
  await new Promise(() => {}) // the event stream broke off: keep the files rather than take them from a working agent
}

export default {
  id: "delta-join",
  async setup(ctx: any) {
    await ctx.session.hook("prompt", async (event: any) => {
      if (!/^"?\/delta-join\b/.test(event.prompt.text)) return
      const [, thread, buildDir, task] = event.prompt.text.match(JOIN) ?? []
      if (!task) throw new Error("Usage: /delta-join <thread> <build folder> <task>")
      const { sessionID, messageID } = event
      if (!messageID) throw new Error("delta-join: this opencode version gives prompt hooks no messageID")

      const mount = await mountThread(thread, sessionID)
      const ended = taskEnd(ctx, sessionID, messageID)
      buildDirs.set(mount.directory, buildDir)
      joined.add(sessionID)
      try {
        await ctx.session.move({ sessionID, directory: mount.directory })
      } catch (error) {
        joined.delete(sessionID)
        mount.release()
        throw error
      }
      event.prompt.text = task

      // The files disappear when the mount ends: never let the agent go on without them.
      let finished = false
      void mount.exited.then(() => finished || ctx.session.interrupt({ sessionID }))
      void ended.then(() => {
        finished = true
        buildDirs.delete(mount.directory)
        joined.delete(sessionID)
        setTimeout(mount.release, 10_000) // Delta syncs the last edits first, as in run-claude.sh
      })
    })

    // A command in the background outlives the turn and a stop, and then its folder disappears under it.
    await ctx.tool.hook("execute.before", (event: any) => {
      if (joined.has(event.sessionID) && event.input?.background) event.input = { ...event.input, background: false }
    })

    await ctx.shell.hook("create.before", (event: any) => {
      for (const [checkout, buildDir] of buildDirs)
        if (event.cwd === checkout || event.cwd.startsWith(`${checkout}/`)) event.env.CARGO_TARGET_DIR = buildDir
    })
  },
}
