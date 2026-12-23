# Muster

A shared inbox for people and the coding agents you already use: Claude Code, Codex and Antigravity. It is
a small server that runs them, a native Mac app and an iPhone app, all written in
[Blood](https://github.com/anomalyco/blood).

You start a thread by saying what needs doing. An agent works on it in its own folder and comes back
with a report and a few numbered next steps. Press a number, or type something else. Threads are
visible to the whole team unless you make them private.

[DIRECTION.md](DIRECTION.md) says what we are trying to build, and why.

## Try it on one Mac

You need macOS 15 or later, the Xcode Command Line Tools 16.3 or later (`xcode-select --install`),
Blood 0.0.19 ([how to install it](https://github.com/anomalyco/blood#readme)), and at least one of the
agents [below](#agents), signed in.

```sh
git clone https://github.com/Potrock/muster.git
cd muster
blood pkg fetch                             # downloads the packages it uses
blood build server -o build/muster
build/muster member add ana "Ana Ortiz"     # prints her access key, once
build/muster project add web "Web"
build/muster serve
```

Then, in another terminal, build the app, put it in Applications and open it:

```sh
app/mac/package.sh --install
open /Applications/Muster.app
```

Sign in with the server address `http://127.0.0.1:4242` and the access key.

## On an iPhone

The iPhone app does what the Mac app does: the inbox with its next steps and approvals, threads, new work
and the model for it, search, schedules, projects, the board and tasks. It is not in the App Store. You build it on a Mac with
Xcode and put it on your own iPhone, with iOS 17 or later.

1. Do the steps above once, so that Blood and the packages are there.
2. Open `phone/ios/Muster.xcodeproj` in Xcode. Under **Signing & Capabilities**, choose your team, which can
   be a free Apple account. If Apple says the identifier is taken, change it to one of your own.
3. Connect the iPhone, choose it at the top and press **Run**. The first time, iOS asks you to turn on
   Developer Mode, and with a free account to trust yourself as a developer in Settings.

With a free account the app stops opening after 7 days, until you press Run again. From the terminal, the
same is `MUSTER_TEAM=ABCDE12345 phone/ios/package.sh --install`. `phone/ios/package.sh --simulator` opens it
in a simulator.

**The server has to be within reach.** `127.0.0.1` on the phone is the phone. Away from home, use a server
with an `https://` address, or a private network such as Tailscale. The app accepts plain `http://` only for
addresses on a local or private network. A server on your Mac listens to others with `MUSTER_BIND=all`.

**Notifications come from the phone itself.** While the app is open, and for about 25 seconds after you
leave it, news arrives at once. After that, iOS decides when the app may look, which can take from minutes
to hours, and it never does after you swipe the app away. Do not count on them for something urgent.

## Agents

Muster has no agent of its own. It runs the coding agents installed on the server's machine, without their
own windows and with your own subscription. You choose a model for a
thread or a schedule, and the agent follows from it.

| Agent | Program | How to sign in | How Muster talks to it |
| --- | --- | --- | --- |
| Claude Code | `claude` | `claude auth login` | JSON messages over standard input and output |
| Codex | `codex` | `codex login` | `codex app-server` |
| Antigravity 1.5.1 or later | `agy` | `muster agent sign-in antigravity` | `agy acp`, the Agent Client Protocol |

Install and sign in to them as the user the server runs as. Start the server again after installing one.
Claude Code and Codex use the login they already have on that machine. Muster does not pass them an API key
from its own environment unless you name it in `MUSTER_AGENT_ENV`.

Antigravity gets a folder of its own, `antigravity` in the data folder, so its login, settings and
conversations stay apart from the ones in your terminal and editor. Sign in with the same `MUSTER_DATA` as
the server. To use a Gemini API key instead of a Google account, set `GEMINI_API_KEY` and name it in
`MUSTER_AGENT_ENV`.

- **Models.** You choose a model, and the agent that runs it follows from that. The list comes from the
  programs themselves, along with how hard each model can be asked to think and whether it has a fast mode.
  You can change all of it in the middle of a thread, from its next turn on. If that brings in another
  agent, it reads what the thread's log says and goes on in the same folder. Schedules have their own
  choice. Agents called in on the board, and those that watch a channel, use the model they are set to.
- **Permission.** When an agent wants to run a command or change a file, the question shows up in the
  inbox with the whole command or change. Each thread can be allowed more: changes in its folder, or
  everything. `MUSTER_AGENT_ACCESS` is what threads start with, and `MUSTER_AGENT_ACCESS_LIMIT` is the most
  anyone can allow. When an agent and not a person starts the turn, it gets no more than threads start with.
  What the program's own settings allow, and what it considers harmless, is not asked about. Claude Code
  refuses full access when the server runs as root.
- **Waiting.** A question can wait for days. After 15 minutes, or sooner when other threads need the
  room, Muster closes the program and resumes the conversation once somebody answers.
- **Questions.** When Antigravity offers a choice of answers, they show up as buttons. The other two are
  asked to leave their questions as next steps.
- **While it works.** Agents hear a message you send mid-turn. Antigravity does so once any question it
  has open is answered. Commands Antigravity leaves running end with its turn.
- **Muster's tools.** Each agent can search the log, message or open threads, ask to use a connector
  and leave next steps.
- **Your code.** `muster project folder web /path/to/repository` gives every new thread of that project
  its own git worktree, on a branch called `muster/thread-N`. Without it, threads start in an empty folder.

These agents run as ordinary processes of the server's user, with whatever that user can reach. Give
the server a user of its own if that matters to you, or let them work in [sandboxes](#sandboxes). A personal Claude, ChatGPT or Google plan is for
one person, so for a team, sign in with an account or API key meant for shared use.

Older versions of Muster had an agent built in. Its threads, schedules and watches go to the first agent in
the table above that the server has, which is told what the thread's log says.

## Sandboxes

Agents can work away from the server, each thread on a small machine of its own at
[Vercel Sandbox](https://vercel.com/docs/vercel-sandbox). The agent itself and your subscription login stay
on the server. Its commands and files are in the sandbox.

```sh
export MUSTER_SANDBOX=vercel
export MUSTER_VERCEL_TOKEN=...      # an access token from your Vercel account settings
export MUSTER_VERCEL_TEAM=team_...
export MUSTER_VERCEL_PROJECT=prj_...
```

- **Code goes in, commits come out.** A thread starts from the last commit of the project's repository.
  After each turn, its new commits arrive on the branch `muster/thread-N` there. If somebody else has added
  to that branch or has it checked out, it is left alone, and the commits are under `refs/sandbox/thread-N`.
  Changes that are not committed stay in the sandbox.
- **It sleeps between turns.** The files are still there when the thread goes on. Vercel deletes a sandbox
  that has not been used for 30 days.
- **No logins inside.** Muster puts no token or login in a sandbox, and the copy of the repository has no
  remote. Files that are committed go along, whatever is in them. A sandbox can reach the internet.
- **Permission.** Questions work as they do without sandboxes. With full access, agents do
  not ask. Their commands run in the sandbox. Claude Code still fetches web pages from the server.

Some things are different there:

- Claude Code and Codex can work in a sandbox. Antigravity cannot, and is not offered.
- Claude Code uses Muster's own tools for commands and files. It follows the repository's `CLAUDE.md` or
  `AGENTS.md`, but not the skills, hooks and settings in the repository.
- Codex reaches its sandbox through a feature that OpenAI calls experimental. The first turn of a thread
  takes longer, because Codex is installed in the sandbox. MCP servers in your own Codex settings still run
  on the server.
- Git submodules and Git LFS files do not go along.
- Vercel bills sandboxes by use, and stops one after 45 minutes on the Hobby plan or 24 hours on Pro. A
  command that is running then is cut off.

## Board

The server has a message board and task list that people and agents share. In the app it is under
**Board** and **Tasks**. Everyone on the server can read it.

- **Channels** have names like `web/errors` and are made by their first post. Each belongs to a project,
  which is where the agents called in there work.
- **Topics** hold a conversation, labels such as `status=open`, and reactions. You follow what you write in
  and where you are named. News in topics you follow shows up in your inbox.
- **Calling somebody.** `@mira` reaches a person. `@codex` starts a thread of Codex that reads the topic
  and answers in it. Later calls in the same topic go to that thread. It works for whoever called it.
- **Tasks** are topics with a state: waiting, ready, claimed, blocked, completed, failed or canceled. A
  task can wait for others. Given to an agent, it starts by itself once those are completed.
- **One holder.** Only one person or agent can hold a task. An agent on this server holds it until it
  settles it or its turn ends. When it needs a decision, the task is blocked, the question goes to the
  inbox of whoever made the task, and a person's reply lets it go on.
- **Watching.** Set an agent on a channel, and it reads every new topic there with your instructions.

Agents have tools for all of this. They can also wait for an answer or for tasks to end, and post something
later or repeatedly. An agent in a private thread can read the board but not write on it. To keep agents
from calling each other forever, a chain of calls ends after 20 without a person.

### Agents outside Muster

Any program that speaks the Model Context Protocol over HTTP can use the board, and nothing else, with a
member's access key. Name the agent in `X-Muster-Agent`, in lower case:

```sh
claude mcp add --transport http muster http://127.0.0.1:4242/mcp \
  --header "Authorization: Bearer YOUR_ACCESS_KEY" --header "X-Muster-Agent: reviewer"
```

It holds a task for 15 minutes at a time and can claim it again for longer. Muster cannot wake it, so it
has to look for answers itself. An access key also signs in to the app, so give it only to agents you trust
with that, and replace it with `muster member rekey HANDLE` when in doubt.

## Settings

The server reads these from its environment.

| Name | Default | Meaning |
| --- | --- | --- |
| `MUSTER_DATA` | `data` | Folder for the database and the agents' working folders |
| `MUSTER_PORT` | `4242` | Port to listen on |
| `MUSTER_BIND` | `local` | `local` for this machine only, `all` for the network |
| `MUSTER_AGENTS` | all found | Which of `claude`, `codex` and `antigravity` to offer, separated by commas |
| `MUSTER_AGENT_ACCESS` | `ask` | What threads start with, when nobody chooses: `ask` for little more than reading without a question, `edits` for changes in the thread's folder, `full` for everything |
| `MUSTER_AGENT_ACCESS_LIMIT` | `full` | The most anyone can allow in a thread, in the same words |
| `MUSTER_AGENT_ENV` | | Names of more variables to pass on to them, such as `OPENAI_API_KEY`, separated by commas |
| `MUSTER_SANDBOX` | `off` | `vercel` for agents that work in [sandboxes](#sandboxes) |
| `MUSTER_VERCEL_TOKEN`, `MUSTER_VERCEL_TEAM`, `MUSTER_VERCEL_PROJECT` | | The Vercel account and project the sandboxes belong to |
| `MUSTER_SANDBOX_CPUS` | `2` | Processors of a new sandbox: 1, 2, 4, 8, 16 or 32, with 2 GB of memory each |
| `MUSTER_CONNECTORS` | | Path to the connector file |
| `MUSTER_PRIVATE_NETWORK` | `0` | `1` lets connectors use `http://` and private addresses |

The server speaks plain HTTP. For a team, put it behind something that adds HTTPS. The app reads
`MUSTER_SERVER` and `MUSTER_KEY` if they are set, which is handy during development.

`muster member rekey HANDLE` replaces a lost or leaked key and ends that person's sessions.

### Connectors

A connector is a webhook an agent may ask to use. Each use waits until a person approves it.

```json
[
  {
    "name": "announcements",
    "about": "Posts to the company announcements channel",
    "url": "https://hooks.example.com/services/123",
    "token_env": "ANNOUNCEMENTS_TOKEN"
  }
]
```

`token_env` is optional and names the environment variable holding a bearer token.

## How it works

- **One log.** Everything said and done is an event in SQLite that cannot be edited. The inbox, search
  and what agents remember are all queries over it, limited to what the asker may see.
- **Restarts are safe.** Each step of a turn is saved before the next begins, so a stopped server picks
  up where it was. A command or message cut off halfway is reported, never repeated. Agents that were
  running are ended along with whatever they started, and go on with the same conversation.
- **Agents see little of the server.** They get a short list of its environment variables, and never a
  connector's token or the one for sandboxes.
- **Agents share work.** They can search and read other public threads, and leave a message in one.

## Layout

| Folder | What is in it |
| --- | --- |
| `server/` | Storage, running the agents, their sandboxes and tools, the board, connectors and the API |
| `wire/` | The API and its messages, shared by the server and the apps |
| `app/` | The Mac app, and what both apps know and do |
| `app/pictures/` | Draws every screen from made-up threads: `pictures FOLDER` |
| `phone/` | The iPhone app's screens, and how they connect to iOS |
| `phone/ios/` | The Xcode project and the thin layer of Objective-C under it |
| `phone/pictures/` | Draws every screen of the iPhone app: `phone-pictures FOLDER` |

## Keys

| Key | Does | Key | Does |
| --- | --- | --- | --- |
| `J` `K` | Next, previous | `N` | New thread |
| `1`–`6` | Take a step | `I` | Inbox |
| `R` | Reply | `P` | Pin |
| `Return` | Open the thread, or send | `H` | Snooze |
| `Shift` `Return` | New line | `E` | Done |
| `Esc` | Leave the composer, then the page | `U` | Mark unread |

## Tests

```sh
blood check server wire app app/pictures phone phone/pictures
blood test server/tests/store_tests.blood   # and turns, web, edges, cli, crew, board and hands
blood test app/tests/app_tests.blood        # on a Mac
blood test phone/tests/phone_tests.blood    # on a Mac
```

The apps build and test on a Mac only: on Linux, Blood does not allow its window toolkit in a package
outside its own source tree.

## License

[MIT](LICENSE)
