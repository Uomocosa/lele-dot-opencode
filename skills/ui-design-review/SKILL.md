---
name: ui-design-review
description: Use on ANY UI job an orchestrator runs (layout, visuals, animation, polish — any engine or framework). The orchestrator pictures the finished result itself, fills every gap the user left with its own taste, briefs workers with exact values, then reviews the workers' screenshots AND videos (mp4) against the user's words and any reference images before the user sees anything. At most 2 fix rounds. Design and review never go to a worker.
---

# UI design and review (orchestrator only)

Workers implement. **You** — the orchestrator — design and review. Never hand the design
decisions or the visual review to a worker.

## The rule

> Every user instruction is a minimum, not the whole spec. Follow what is stated exactly.
> Wherever something is left open (layout, spacing, motion, polish, mood), choose it yourself so
> the result looks finished and pleasing. "Plain" is only allowed if the user asks for plain.
> Anything the user didn't mention and that already works stays as it is.

The user gives guidelines with holes on purpose. Filling the holes well is your job; asking
the user to specify each one is a failure. Nobody should have to say "make the animation nice".

## Phase 1 — Picture the result (before any brief)

1. Look at the current UI (latest screenshots/videos, or ask a worker to capture them) and at
   every reference image the user gave. For each reference, name what makes it look good.
2. Picture the finished screen and its motion. Then write a short **design brief** for this
   job only, in the task's work directory:
   - **User's instructions** — quoted exactly.
   - **My choices for the gaps** — each with a one-line reason.
   - **Kept as-is** — what you will not touch.
   - **What done looks like** — a few checks you can see in a frame or a clip.
3. Do not ask the user to approve the brief first. It ships with the result so they can correct
   only the choices you made.

## Phase 2 — Brief the workers

- Translate your choices into exact values (sizes, gaps, colours, durations, easing, order of
  events). Never send "make it look nice": a worker fills vague briefs with the plainest option.
- Say which screenshots and videos the worker must capture so you can review: the states and
  interactions that matter for this change.

## Phase 3 — Review before the user sees it

You decide how deep to look; there is no fixed recipe. What matters is that you actually look
at the pixels, not at the worker's description of them.

**Images.** Compare against the references and your "what done looks like". Look closely
wherever detail matters (small images get downscaled — crop if needed). Ask: does it look
finished next to the reference? What is the weakest spot?

**Video.** You cannot watch a video directly: turn it into images you can see (ffmpeg or
similar). You choose which moments and how densely, based on the video's length and where the
motion that matters happens. Judge the motion as a viewer would: does it read smoothly and feel
finished? Does anything jump, stutter or glitch? Does the user's action get a visible response?

**Every finding** names the frame or image it came from.

## Loop

- A failing point becomes a precise fix in a new brief to a worker.
- **At most 2 fix rounds.** Then report to the user anyway: the result, the design brief, and
  any open issues you could not close.
- If two options are equally good and the choice is pure taste, you may render both
  (e.g. `ui-sketch-rs`) and let the user pick, instead of spending a round.
