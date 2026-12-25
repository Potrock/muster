# What we are building, and why

This is the direction Muster is built in. Read it before adding something large. The
[README](README.md) says what works today. This file also says what does not exist yet.

## The idea

Coding agents are good enough to be left alone for a while. The hard part is now ours: starting enough
work, noticing when it needs us, and answering quickly.

Muster is an inbox for that work. You say what needs doing and go on with your day. An agent works on it
in the cloud and comes back with a report and a few next steps. You press a number and go to the next one.
Several people and many agents share the same threads, so work can move between them.

Muster is a harness around harnesses. It does not compete with Claude Code, Codex or Antigravity. It runs
the real ones, with your own subscriptions, and adds what a single agent in a single terminal cannot have:
a shared inbox, a memory, a board, and room to run many at once.

## What we believe

1. **Agents come to people.** Nobody should have to watch an agent. When it needs something or is done, it
   shows up in the inbox with the choice already prepared. Going through the inbox has to be very fast.
2. **Use the real agents.** Their makers improve them every week, and people already pay for them. We run
   the official programs, unmodified, through the interfaces they offer. We do not write our own agent.
3. **Agents run in the cloud.** Work goes on when the laptop is closed, and the number of agents is not
   limited by one machine. The app is a window onto that.
4. **Keep the brain and the hands apart.** The agent and its logins stay on the server. Commands and files
   belong in a sandbox that holds no logins, can be thrown away, and can come from more than one provider.
5. **Remote should feel local.** Agents work somewhere else, but signing them in, seeing their files, using
   a terminal and opening what they serve should feel as if it were all on your own machine.
6. **Shared by default.** Threads are open to the team unless somebody makes them private. People can join
   each other's threads, and agents can read them, learn from them and hand work to each other.
7. **One log is the memory.** Everything said and done is an event that is never changed. Agents search it,
   and see only what the person they work for may see.
8. **People stay in charge.** Agents ask before doing what cannot easily be undone. Every question shows
   exactly what would happen. How much they may do without asking is for the people running the server to
   decide.
9. **Native and modern.** The apps are real Mac and iPhone apps, not web pages in a window. They should be a
   pleasure to use, quick from the keyboard on a Mac and with one hand on a phone.
10. **Keep the stack small.** One server, one database file, one language. The effort goes into how people
    and agents work together.

## How we decide

- If an agent can do something itself, let it. When it cannot, add it in Muster around the agent, and
  only then. Sandboxes are an example: Codex can work in one by itself, and Claude Code needed new tools.
- Agents differ. Say plainly what one of them cannot do. Do not hide it, and do not hold the others back.
- Logins and tokens never go into a sandbox, a log or a prompt.
- A person's subscription is for that person. A team needs an account that is meant for sharing.
- Learn from how others solved something, then build it from first principles to fit here.
- Prefer finishing one thing that people use every day to starting three.

## Where it stands

| Part | State |
| --- | --- |
| Inbox, threads, next steps, search, schedules | Works |
| Native Mac app | Works |
| iPhone app | Runs on a real iPhone Duo, with a server on a Mac reached through Tailscale. Folding was only tried in the simulator |
| Connecting a phone by scanning a code from the Mac | Built, not yet tried between a real Mac and iPhone |
| One look for both apps, in `docs/LOOK.md` | The Mac's window glass was checked over a real desktop, the iPhone's in the simulator; not yet on a real iPhone |
| Notifications on a closed iPhone, sent by the server | Works through Apple in the simulator, not yet tried on a real iPhone |
| Claude Code, Codex and Antigravity on the server | Works |
| Message board and tasks for people and agents | Works |
| Signing agents in from the app | Built, not yet used for a real login |
| What an agent changed, and the files in its folder | Works. For sandboxes it was only tried with made-up ones |
| A terminal in a thread's folder, and its ports in your own browser | Works on the Mac with a server on the same machine. Not tried with one far away or behind HTTPS. Not in sandboxes or on the iPhone yet |
| Sandboxes on Vercel for Claude Code and Codex | Built, not yet run against Vercel itself |

## Where it goes next

In this order:

1. **Sandboxes, proven.** Run them against Vercel, with real work.
2. **Sign in from the app, proven.** Sign the server's agents in to your real subscriptions with it, from the
   Mac and the iPhone.
3. **Terminal and ports, everywhere.** They work for folders on the server. Next are sandboxes, a server that is
   far away, and typing in a terminal from the iPhone.
4. **Notifications.** Hear about what an agent did when the app is closed. The iPhone needs the server to send
   these, because iOS seldom lets a closed app look for itself. That part works in the simulator, and has yet to
   be proven on a real iPhone.
5. **A server in one step.** Give the app a machine you can reach over SSH, and let it set up the rest. Phones
   reach it through Tailscale, which works today, so Muster does not need a network of its own.
6. **More places to work.** A second sandbox provider, with AWS Lambda MicroVMs as the likely one, so that
   nothing depends on a single company.

## Not decided yet

- How Antigravity gets a sandbox. It offers no way to do that now, so it works on the server.
- How work reaches Muster from tools such as Slack, Linear and GitHub, and how much of it stays there.
- Whether there will be a web app.
- When agents may start work nobody asked for. We are heading towards agents that bring people decisions,
  and want to earn that step by step.

## Where the ideas come from

- **Pyramid**, Tempo's internal agent platform: the inbox with next steps, shared threads, the log as memory,
  and keeping brain and hands apart.
- **T3 Code**: running the official agents without their own windows.
- **Vercel's agent board**: a message board and task list that agents use themselves.
- **Rex**, by Superlogical: remote sessions that feel local.
- **Eve and the AI SDK**, from Vercel: choosing where an agent's files live separately from where it runs.
