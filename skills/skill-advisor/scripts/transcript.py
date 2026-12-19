#!/usr/bin/env python3
"""Read-only view of local Claude Code transcripts: find | stats | show | follow <link, name or path>."""
import glob, hashlib, json, os, re, sys, time
from datetime import datetime

CLAUDE = os.path.expanduser('~/.claude')
CTX_STEP = 50_000


def find(target):
    if os.path.isfile(target):
        return [os.path.abspath(target)]
    link = re.search(r'session_\w+', target)
    files = {os.path.basename(f)[:-6]: f for f in glob.glob(f'{CLAUDE}/projects/*/*.jsonl')}
    ids = set()
    for p in glob.glob(f'{CLAUDE}/sessions/*.json'):
        try: d = json.load(open(p))
        except (OSError, ValueError): continue
        if (link and d.get('bridgeSessionId') == link[0]) or d.get('name') == target or d.get('sessionId') == target:
            ids.add(d.get('sessionId'))
    hits = [files[i] for i in ids if i in files]
    if not hits and not link:
        title = f'"customTitle":{json.dumps(target)}'
        hits = [f for f in files.values() if title in open(f, errors='ignore').read()]
    return sorted(hits, key=os.path.getmtime, reverse=True)


def events(lines, calls=None):
    """Yield (line number, time, kind, text, extra) for the main conversation. `calls` keeps open tool calls."""
    calls, seen = {} if calls is None else calls, set()
    for i, raw in lines:
        try: d = json.loads(raw)
        except ValueError: continue
        if d.get('isSidechain'): continue
        m = d.get('message') or {}
        ts = d.get('timestamp') or ''
        u = m.get('usage')
        if u and m.get('id') not in seen:
            seen.add(m.get('id'))
            yield i, ts, 'ctx', '', sum(u.get(k) or 0 for k in
                ('input_tokens', 'cache_read_input_tokens', 'cache_creation_input_tokens'))
        c = m.get('content')
        for b in [{'type': 'text', 'text': c}] if isinstance(c, str) else c or []:
            k = b.get('type')
            if k == 'text':
                yield i, ts, 'meta' if d.get('isMeta') else d.get('type'), b['text'], None
            elif k == 'tool_use':
                label = b['name'] + ' ' + (b['input'].get('description') or json.dumps(b['input']))
                calls[b['id']] = (ts, label)
                yield i, ts, 'call', json.dumps(b['input']), b['name']
            elif k == 'tool_result':
                r = b.get('content')
                r = r if isinstance(r, str) else ' '.join(x.get('text', '') for x in r or [] if isinstance(x, dict))
                t0, label = calls.pop(b.get('tool_use_id'), (ts, '?'))
                yield i, ts, 'error' if b.get('is_error') else 'result', r, (label, seconds(t0, ts))


def seconds(a, b):
    p = lambda s: datetime.fromisoformat(s.replace('Z', '+00:00'))
    return int((p(b) - p(a)).total_seconds()) if a and b else 0


def line(i, ts, kind, text, n):
    print(f'[{i} {ts[11:19]} {kind}] ' + ' '.join(text.split())[:n], flush=True)


def stats(path):
    ctx, sizes, skills, bad = [], [], [], []
    for i, ts, kind, text, extra in events(enumerate(open(path, errors='ignore'))):
        if kind == 'ctx': ctx.append((i, ts, extra)); continue
        label = extra[0] if kind in ('result', 'error') else text
        sizes.append((len(text), i, ts, kind, label))
        if kind == 'call' and extra == 'Skill': skills.append(json.loads(text).get('skill'))
        if kind == 'error': bad.append((i, ts, 'ERROR', f'{label} => {text}'))
        if kind in ('result', 'error') and extra[1] > 120: bad.append((i, ts, 'SLOW', f'{extra[1]}s {label}'))
    print('context (tokens):')
    last = None
    for i, ts, t in ctx:
        if last is None or t - last >= 10_000 or t < last or i == ctx[-1][0]:
            print(f'  line {i} {ts[11:19]} {t // 1000}k'); last = t
    print('skills loaded with the Skill tool:', ', '.join(map(str, skills)) or 'none')
    print('largest texts (characters, about 3-4 per token):')
    for n, i, ts, kind, label in sorted(sizes, reverse=True)[:15]: line(i, ts, f'{kind} {n}', label, 200)
    print('errors and steps over 2 minutes:')
    for b in bad: line(*b, 300)


def follow(path):
    """Follow the file and conversations started later in its folder. Offsets persist: re-arming misses nothing."""
    state = os.path.expanduser(f'~/.cache/skill-advisor/{hashlib.sha1(path.encode()).hexdigest()[:12]}.json')
    os.makedirs(os.path.dirname(state), exist_ok=True)
    folder = os.path.join(glob.escape(os.path.dirname(path)), '*.jsonl')
    try: st = json.load(open(state))
    except (OSError, ValueError):
        st = {'offset': {path: os.path.getsize(path)}, 'ctx': {},
              'ignore': [f for f in glob.glob(folder) if f != path]}
    calls = {}
    while True:
        for f in glob.glob(folder):
            if f in st['ignore']: continue
            if f not in st['offset']:
                st['offset'][f] = 0
                print(f'NEW conversation {f}', flush=True)
            start = st['offset'][f]
            if os.path.getsize(f) <= start: continue
            with open(f, 'rb') as h:
                h.seek(start)
                data = h.read()
            data = data[:data.rfind(b'\n') + 1]
            st['offset'][f] = start + len(data)
            for ev in events(enumerate(data.splitlines()), calls): report(ev, f, st['ctx'])
        with open(state + '.tmp', 'w') as h: json.dump(st, h)
        os.replace(state + '.tmp', state)
        time.sleep(3)


def report(ev, f, ctx):
    _, ts, kind, text, extra = ev
    say = lambda k, t, n: print(f'[{ts[11:19]} {k}] ' + ' '.join(t.split())[:n], flush=True)
    if kind == 'ctx':
        if extra // CTX_STEP > ctx.get(f, 0):
            say('CTX', f'{extra // 1000}k tokens', 60)
        ctx[f] = extra // CTX_STEP
    elif kind == 'user': say('USER', text, 1500)
    elif kind == 'assistant': say('AGENT', text, 900)
    elif kind == 'call' and extra in ('AskUserQuestion', 'ExitPlanMode'): say(extra, text, 1500)
    elif kind == 'error': say('ERROR', f'{extra[0]} => {text}', 400)
    if kind in ('result', 'error') and extra[1] > 120: say('SLOW', f'{extra[1]}s {extra[0]}', 200)


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in ('find', 'stats', 'show', 'follow'):
        sys.exit('usage: transcript.py find|stats|show|follow <link, name or path> [show: first line] [show: characters]')
    hits = find(sys.argv[2])
    if not hits: sys.exit(f'no local transcript for {sys.argv[2]!r}')
    if sys.argv[1] == 'find':
        for f in hits: print(time.strftime('%Y-%m-%d %H:%M', time.localtime(os.path.getmtime(f))), f)
        return
    if len(hits) > 1: print(f'{len(hits)} conversations match, using the newest: {hits[0]}', flush=True)
    if sys.argv[1] == 'stats': stats(hits[0])
    if sys.argv[1] == 'follow': follow(hits[0])
    if sys.argv[1] == 'show':
        first, n = (int(x) for x in (sys.argv[3:] + ['0', '700'][len(sys.argv) - 3:])[:2])
        for i, ts, kind, text, _ in events(enumerate(open(hits[0], errors='ignore'))):
            if i >= first and kind != 'ctx' and text: line(i, ts, kind, text, n)


if __name__ == '__main__':
    main()
