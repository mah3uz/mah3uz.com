---
title: Everything feels local, and nothing runs unasked
published_at: 2026-12-09T09:00:00+06:00
topics: [engineering, security, operations]
excerpt: Insensical v0.10.0 makes a server on the other side of the world feel like this computer. Its ports open in your browser with one click, files dropped on its panes land there, and its work comes back after a restart. Each of those had to decide exactly what may happen with nobody asking.
featured_image: art/posts/feels-local.svg
---
Your terminal is here. Your work is on a server nine thousand kilometres away. For most of my career, the space between
the two has been filled with small rituals: `ssh -L 3000:localhost:3000` to see a dev server, `scp` to get a screenshot
to the machine where it's needed, a note of which ports are already forwarded, and after a reboot, every session started
again by hand.

[Insensical](/projects/insensical), my terminal multiplexer, released `v0.10.0` on 8 December, four weeks and 486 commits
after `v0.9.1`. Its headline is **everything feels local**. Ctrl+click a `localhost` address in another machine's pane, and
it opens in your browser here. Drop files on that pane, or paste a screenshot, and they land on that machine with their
paths typed for the agent working there. And when the machine restarts, your work comes back: Claude Code picks up the
same session, Neovim reopens your files, tmux joins its session again.

!embed[insensical v0.10.0: everything feels local](https://youtu.be/5MCFRYtvKmM art/posts/everything-feels-local/film.jpg 1:19)

Each of those is a thing insensical now does on your behalf, and the same release taught it to do more while you're
away: lasting rules that act at a time you set, and news that follows you to your phone. More and more of what types
`isc` isn't a person at all, but a coding agent. Almost all of the work went into one question: what may a program do
for you, with nobody there to say no?

## I gave it to an agent first

Before any code, I gave `isc` `v0.9.1` to an agent that had never used it, with a list of ordinary jobs: start a dev
server and tell me its address, run the tests beside me and show only the failures, ask the REPL in the other pane,
restart the server in place. It made 352 calls and logged every one with its output, exit code and time.

It was a humbling report. The worst finding was `isc ask`, which types a command into a pane and gives back its output
and status. As the first command in a new bash pane, it exited 0 whatever happened: 14 failing commands out of 14. A
four-second build that failed with exit code 9 was reported as passed after a second and a half. After a server restart,
a pane could have an old command waiting unrun at its prompt, and `ask` joined its own text to it and ran the result. The
decision record keeps the example: it *"ran `sleep 600echo` from an old command and a question."*

When a person gets a wrong exit code, they look at the screen and see it's wrong. An agent doesn't look. The exit code
*is* the truth for it, and it will tell you your build passed. So `v0.10.0` is strict about saying only what it knows:

- `isc ask` gives a status only for a command that is sure to be its own. It types only at an empty prompt, and checking
  that and typing are one step on the pane's own thread, so nothing can slip in between.
- Every command ends with one of seven codes: 0 done, 1 failed, 2 wrong usage, 3 no such thing, 4 refused, 124 out of
  time, 130 interrupted. A program's own status no longer comes back as `isc`'s, because a program that exits 3 read as
  "no such pane". With `--json` it's a field, `exit_code`, and errors are one JSON line with a kind and a command to try.
- Each question a pane asks has a number, and `isc agent answer --if-question N` answers only that one. *"A script that
  saw one question can't approve another that took its place, even in the same words."*

Smaller findings were the same in kind: `send` to a pane that didn't exist exited 0, and `ls` started a server just to
say there was nothing. None of these were clever bugs. They were the places where a tool built for a person assumed
someone was looking.

## A port over there, open here

The dev server on the other machine prints `http://localhost:3000`. Ctrl+click it, and insensical forwards that port
over your own `ssh` and opens the page in your browser here. No tunnel to set up, and nothing to remember to close: the
forward lasts as long as its pane.

![Another machine's storefront dev server, open at localhost:3000 in a browser on this computer](art/posts/everything-feels-local/ports-in-one-click.jpg)

Before the click, the pane says what the click will do: "Ctrl+click forwards, then opens localhost:3000". Nothing is
asked of the machine, and nothing listens on this computer, until you click. The port keeps its number here when it's
free, so the address the server printed is the address that works; when it isn't, the window says which one it got. And
the manual says plainly what `ssh -L` never tells you: while a forward is open, any user or program on your computer can
connect to it.

The obvious design was to carry forwards on the link the panes already use. I measured it first. On a line of 2 MiB a
second, a request over the panes' link waited 0.45 seconds behind a forward, instead of under a millisecond. And on a
slower line, six 1 MiB uploads through a forward held up the link's pings until it was dropped after four seconds. On
the panes' own link, that would have taken every pane on that machine with it.

![A port forward on the panes' link: a request waits 0.45 s behind it. On its own ssh link: under a millisecond](art/posts/everything-feels-local/ports.svg)

So forwards have their own `ssh` connection, always a separate TCP connection, where one stuck dev server closes only
itself. A dev server is a thing you expect to misbehave. It must not cost you your shells.

Forwarding also gave me a test that failed one run in four. Until it calls `exec`, a newly started child holds a copy of
every socket the parent has open. A test let go of a port and bound it again, while another test's child still held a
copy, and got `AddrInUse`. It's the same lesson as last month's post about the daemon, one layer down: *children inherit
more than you think.*

## Files, dropped and pasted

Coding agents read screenshots and logs. When the agent runs on a server, the screenshot on your desktop is no use to
it. So you can drop files on a pane, or paste a picture into it with Ctrl+Shift+V.

![Drop on a pane of this machine: its path is typed and nothing is copied. On another machine: each file is sent there first, and the path it has there is typed](art/posts/everything-feels-local/drop.svg)

On this computer, a dropped file's own path is typed, quoted if it needs to be, and nothing is copied, so a folder or a
10 GB file works. On another machine, each file is sent there, kept in `.insensical-uploads` in the pane's directory,
and the path it has *there* is typed. A pasted picture becomes a PNG and goes the same way, on either machine. Either
way, **nothing is run.** The path sits at the prompt and you press Enter yourself.

Most of the rules here are about refusing well:

- **All or nothing.** If any item can't go (a folder or a file over 50 MB to another machine, a name that isn't valid
  text, a pane whose program has ended), nothing is typed or sent. Half a list of paths at a prompt is worse than none.
  A failed upload leaves nothing half kept at either end.
- **Only to the pane that offered.** While you hold files over a pane, it says what it will do with them, or why it
  can't take them. The drop goes only to that pane, and only if it still takes files over the same link. Panes can move
  under a pointer that hasn't.
- **Never a cut path.** On X11, the toolkit reads only 4,096 bytes of the list of dropped files. A list cut there can end
  in a path cut short, and a cut path that exists names a different file. So a drop whose list may have reached that
  limit is refused whole. The decision record weighs it in one line: *"a false alarm costs only a smaller drop."*

## Starting things again

Before `v0.10.0`, a restart gave every pane a fresh shell, and an agent's resume command was typed at the prompt for you to
run. Now Claude Code, Codex, Copilot, Vim, Neovim and tmux start again by themselves, and anything else waits for one
key. The mechanics are the easy part. The question is *which* programs.

The built-in answer is deliberately tiny. What may start by itself is exactly `claude --resume ID`, `codex resume ID` or
`copilot --resume ID`, where `ID` is a lower-case UUID. The reason fits in one row of the decisions log:

> A UUID can't be taken for an option, so nothing that skips an agent's questions can get in, and no list of bad options
> has to be kept up to date.

I rejected a block-list of dangerous flags. Lists like that are always one release behind the program they describe. An
allow-list of one exact shape doesn't age.

![What may start again by itself: one-off runs are never saved, wrappers are not started by themselves, a rule decides the rest, and nothing starts in a directory another user could have made](art/posts/everything-feels-local/gates.svg)

Around that sit a few gates, each from a case that would have gone wrong:

- **A one-off run is never saved.** `claude -p "fix the tests"` or `codex exec` is a task, not a conversation. Bringing
  it back would do the task again. When in doubt it counts as one-off, which only loses a resume.
- **Wrappers stay out.** If the agent was started under `sudo`, `timeout`, a sandbox or a script, starting it again by
  itself would run it outside what the person chose, or without what they chose around it. Every process from the program
  up to the pane's first must be plain: the user's own, in the same namespaces, a shell started only interactively.
- **Arguments are never shell source.** The command reaches the shell as a file of NUL-ended arguments, read once at the
  first prompt after the startup files, and only if the shell is then in the directory it was given. I tested it with
  arguments like `$(touch X)` and `a; b`, and with a function and an alias of the same name as the program. None of them
  ever ran.
- **If it crashed, don't do it again.** If insensical went down without a clean stop within two minutes of starting
  things by itself, nothing starts by itself next time. A resume that causes a crash must not become a crash loop.

Everything else is decided by resume rules in the settings: resume, ask or forget, by exact words and folder. The
strictest rule that matches wins, *"so a `none` can't be undone by a broader `resume`."* Anything no rule covers is
asked about, and asking doesn't mean typing it at a prompt. The pane waits with no shell at all, only the command, its
folder, and Resume and Cancel buttons, because *"a command typed at a shell prompt could be run by a stray Enter."*

And only a person can change these settings. A program in a pane, a paired phone and a guest are all refused with "only
a person can change resume settings". Otherwise an agent could widen the rules for its own next start.

## The review that read the spec back to me

Every piece of this release that could cost someone data or safety got a second reader, a review by someone who hadn't
written it. On resume, that review found something I'd have shipped.

The specification said: *"Only a program that fits a rule is ever saved, so no other command line, and no secret in one,
is written to the disk."* The code saved every program running in the foreground at a stop, and offered it afterwards.
The review's examples were exact. Run `psql postgresql://app:S3cret@db/prod`, update insensical, and the password is now
in a state file and drawn in the waiting pane on your phone. Have `./deploy.sh --prod` running when the daemon crashes,
and afterwards the pane waits, focused, with **Resume (Enter)**. One habitual Enter runs your deploy again.

The fix was the one the spec already asked for: a program is kept only if a rule covers it, and matching nothing isn't
enough.

The same review found a quieter one. A resume started in a directory if it existed. But a directory in a shared `/tmp`
disappears at a reboot, and any other user can make it again under the same name, with files and settings in it that
the program then reads as you. A resume now starts only in a directory owned by its user, or by root with no write
for others.

A week later, the final review of lasting rules found the same thing again: a rule's `run` started in a directory it never
checked was mine. Same threat, second feature, same fix. That's the lesson I keep relearning: when you fix a class of
problem, find every door it can come in by, not just the one it came in through. Here the class is *"starts something
unattended"*, and there were two doors.

The reviews also tested how I recognise "the person". Insensical decides who is asking partly by where they are: a
program found in a pane is a program, not you. An agent could run `setsid -f` to leave its pane and pass that test, and
then forge the notice "A device was paired", in insensical's own words, asking you to remove a device. The check now
also asks which binary the caller is running. I find it useful to remember that every "this is the user" check is a guess
from evidence, and to ask what an agent would need to do to fake each piece.

## Rules, and the wall of questions

The agent trial had tried lasting rules with shell scripts, and that's why they're now in the daemon. A six-line script
restarted a crashing server nine times out of nine, but none of its nine messages arrived. A simple loop "run the tests
after the build" repeated 573 times in a second or two.

`isc rule` carries the limits a script forgets. A rule's fifth go in ten minutes is carried out and then pauses the rule,
so *"five crashes then give five restarts and a pause, as the person expects."* And a go cut short by a crash is never
repeated.

A program in a pane can make a rule too, but only after you say yes. That opened a problem I hadn't thought about:
consent fatigue. A program could ask a hundred times, and you'd click through a wall of questions until you allowed one
by mistake. So each asker gets one question at a time.

The same thinking shaped `isc prompt`, which lets a script ask you to pick or type an answer. If you press Esc to put the
question away, that pane can't ask again for 30 seconds:

> A script that asks until it's answered would put its question back the moment Esc took it away, and the question holds
> the keyboard, so the person couldn't reach that pane or any other.

## Telling your phone once

For the phone, I copied Slack, which by default pushes to your phone a minute after you lock your screen. In insensical, a question
reaches your phone after one to five minutes, and only if it still stands. Only an agent's newest question is sent, one
notification per computer. A pane you walked away from counts as unseen until you use insensical again, so a question in
the pane in front of an empty chair still reaches you.

On Linux, the lock screen speeds that up by reading logind's `LockedHint`, once, a minute after a question starts to
wait, with a two-second limit, and only for your own local session. The reason I trust it is in the row's second half:
*"Any program can set the hint, so it can only bring a question from 2 minutes to 1."* A signal that anyone can forge is
fine to use if it can only make a notice come sooner, never stop one.

## A rule from last month was wrong

In [Keeping a daemon alive](/blog/keeping-a-daemon-alive) I described how the daemon saves the layout during a shutdown:
a save that removes panes waits two seconds, so that shells exiting a moment before the daemon is told can't empty your
projects. That was true, and it had a hole. Every change waited with a removal, so a pane you opened just after closing
another was lost at a stop, and the closed one came back.

Now a pane that is gone stays in the saved layout until two seconds after the last change, sixty at most, and everything
else is saved as usual. A requested stop lets go of what you asked to close. A signal or a crash lets go of nothing.

I'd rather write that correction here than leave the old post as the last word. A decision log helps with that: when
the new row is written, the old reasoning is right there to be checked against.

## How it was built

Most of `v0.10.0` was built in one run of ten days, from 29 November to 8 December, and it started with reading. The
first morning went on it: the agent's trial, a study of the draft resume protocol tried in bash, zsh and fish, and what our
own code did at each place the new features would touch. Each study was written down as a report, so that the jobs
after it could read a decision rather than a discussion.

Then most of it was built by coding agents, as many as eight at once, each in its own worktree and only where their
files didn't meet. Only one job at a time could change the wire protocol, because messages are packed by position and
two changes to it would collide. A job was ten to fifteen minutes of related work, and the rule I gave them, and myself,
was the one I put at the top of the plan: *"Don't overthink and don't try to be clever just keep simple and precise."*

Three habits did most of the work of keeping that honest:

- **Each new test is seen to fail first,** or the report says it wasn't. A test that has never failed hasn't shown it can.
- **Every choice is a row in the decisions log,** with what was rejected. This release added about ninety. They're why
  I could quote the reasons all through this post, and why I could find the rule from last month that was wrong.
- **Security work gets a second reader.** It found the saved passwords, the `/tmp` directories twice, and the forged
  notice.

The agents worked inside a sandbox that hid my real daemon, my agents and my home directory from their tests. It did its
job, and the first attempt to ship `v0.10.0` failed anyway.

The daemon asks each process for its session. The kernel's own threads answer 0, and so does a process whose session
leader is outside the daemon's namespace. The library call it went through must never be given 0. In the sandbox, which
has its own process namespace, the kernel's threads aren't visible at all, so no test ever met one. Outside it, a test
build stopped there and ended the pane's thread, so every `isc ask` that looked for a stopped job failed, and a release
build carried on with a wrong value.

A sandbox is a different machine. It protected my real one, and it was right to, but it also differs in exactly the
ways that matter to a program that reads `/proc`. Before a release, the `isc ask` tests now also run in a sandbox that
keeps a terminal and the shared temporary directory, which is how the release itself runs.

## What carries over

- **Do nothing until asked.** Nothing listens until the click, and nothing runs until you press Enter.
- **All or nothing for a batch.** Half a list of paths is worse than none.
- **Don't share a link between things that can misbehave and things that can't.**
- **Unattended means narrower.** What starts by itself should be an exact allow-list, not a list of what's forbidden.
- **A one-off task is not a session.** Bringing it back runs it again.
- **Tools that agents drive must never guess.** A wrong exit code is a lie an agent will repeat to you.
- **Fix a class at every door.** The `/tmp` problem came in through resume, then through rules.
- **Limit how often anything can ask.** Consent can be worn down.
- **A forgeable signal may only make things sooner,** never stop them.
- **Get a second reader for anything that starts things or keeps secrets.** Mine found what the spec forbade.
- **See a test fail first.** One that has never failed hasn't shown anything.
- **Your test sandbox is a different machine.** Run the release's tests where the release runs.

A server on the other side of the world can feel like this computer. What it took was making every one of those small
conveniences do exactly what it says, and nothing it doesn't.
