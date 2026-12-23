# Muster

A shared inbox for people and AI agents: a small server, and a native Mac app. Both are written in
[Blood](https://github.com/anomalyco/blood).

You start a thread by saying what needs doing. An agent works on it in its own folder and comes back
with a report and a few numbered next steps. Press a number, or type something else. Threads are
visible to the whole team unless you make them private.

## Try it on one Mac

You need macOS 15 or later, the Xcode Command Line Tools 16.3 or later (`xcode-select --install`), and
Blood 0.0.19 ([how to install it](https://github.com/anomalyco/blood#readme)).

```sh
cd muster
blood build server -o build/muster
build/muster member add ana "Ana Ortiz"     # prints her access key, once
build/muster project add web "Web"
MUSTER_MODEL=rehearsal build/muster serve   # a scripted agent; no API key needed
```

Then, in another terminal, build the app, put it in Applications and open it:

```sh
app/mac/package.sh --install
open /Applications/Muster.app
```

Sign in with the server address `http://127.0.0.1:4242` and the access key.

For real work, leave `MUSTER_MODEL` out and give Muster at least one agent, as described next.

## Agents

Muster runs the coding agents installed on the server's machine, without their own windows. When it
has more than one, you choose the agent when you start a thread or a schedule.

| Agent | Program | How to sign in | How Muster talks to it |
| --- | --- | --- | --- |
| Claude Code | `claude` | `claude auth login` | JSON messages over standard input and output |
| Codex | `codex` | `codex login` | `codex app-server` |
| Antigravity 1.5.1 or later | `agy` | `muster agent sign-in antigravity` | `agy acp`, the Agent Client Protocol |
| Muster's own | none | `ANTHROPIC_API_KEY` | The Claude API |

Install and sign in to them as the user the server runs as. Start the server again after installing one.
Claude Code and Codex use the login they already have on that machine. Antigravity gets a folder of its
own, `antigravity` in the data folder, so its login, settings and conversations stay apart from the ones
in your terminal and editor. Sign in with the same `MUSTER_DATA` as the server. To use a Gemini API key
instead of a Google account, set `GEMINI_API_KEY` and name it in `MUSTER_AGENT_ENV`.

- **Permission.** When an agent wants to run a command or change a file, the question shows up in the
  inbox with the whole command or change. `MUSTER_AGENT_ACCESS` lets it do more without asking. What
  the program's own settings allow, and what it considers harmless, is not asked about.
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
the server a user of its own if that matters to you. A personal Claude, ChatGPT or Google plan is for
one person, so for a team, sign in with an account or API key meant for shared use.

Muster's own agent needs an Anthropic organization with 30-day data retention for its default model. Its
commands run in Docker unless you choose otherwise with `MUSTER_HANDS`.

## Settings

The server reads these from its environment.

| Name | Default | Meaning |
| --- | --- | --- |
| `MUSTER_DATA` | `data` | Folder for the database and the agents' working folders |
| `MUSTER_PORT` | `4242` | Port to listen on |
| `MUSTER_BIND` | `local` | `local` for this machine only, `all` for the network |
| `MUSTER_MODEL` | `claude` | Muster's own agent: `claude`, or `rehearsal` for a scripted one |
| `ANTHROPIC_API_KEY` | | Turns on Muster's own agent. Not needed when another agent is installed |
| `MUSTER_AGENTS` | all found | Which of `claude`, `codex` and `antigravity` to offer, separated by commas, or `none` |
| `MUSTER_AGENT_ACCESS` | `ask` | What they may do without asking: `ask` for little more than reading, `edits` for changes in the thread's folder, `full` for everything |
| `MUSTER_AGENT_ENV` | | Names of more variables to pass on to them, such as `OPENAI_API_KEY`, separated by commas |
| `MUSTER_MODEL_ID` | `claude-opus-5-6` | Which Claude model |
| `MUSTER_EFFORT` | `medium` | How hard it thinks: `low`, `medium`, `high`, `xhigh` or `max` |
| `MUSTER_HANDS` | `docker` | Where commands run: `docker`, `local` or `off`. `local` when rehearsing |
| `MUSTER_HANDS_IMAGE` | `debian:stable-slim` | Image for `docker` |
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
- **Brain and hands are apart.** For Muster's own agent, the server holds the credentials. Commands run in another process with
  an almost empty environment.
- **Agents share work.** They can search and read other public threads, and leave a message in one.

`docker` hands have no network, no privileges and only the thread's folder. `local` hands are ordinary
processes running as the server's user: they are not given the credentials, but they are not contained
either. Use `local` only with instructions you trust.

## Layout

| Folder | What is in it |
| --- | --- |
| `server/` | Storage, the agent loop, tools, connectors and the API |
| `wire/` | The API and its messages, shared by the server and the app |
| `app/` | The Mac app |
| `app/pictures/` | Draws every screen from made-up threads: `pictures FOLDER` |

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
blood check server wire app app/pictures
blood test server/tests/store_tests.blood   # and brain, web, edges, cli and crew
blood test app/tests/app_tests.blood        # on a Mac
```

The app builds and tests on a Mac only: on Linux, Blood does not allow its window toolkit in a package
outside its own source tree.
