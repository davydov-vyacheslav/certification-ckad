# Running the course with a free local LLM (Ollama)

The course is designed for an AI mentor, and Claude Code is a paid tool. This guide sets up the same course with a **free, local model** (Ollama), from a clean machine. Nothing here needs an account or a subscription, and your notes and cluster stay on your computer.

> **Honest expectations.** A small local model is a weaker mentor than a frontier model: it can mis-remember a flag, grade a half-finished answer as passed, or lose the thread in a long session. The course is built so that this is survivable: every task has a **Verify** block that decides pass or fail, and the official docs (`kubectl explain`, kubernetes.io/docs) decide what is true. Treat the model as a task dealer, hint-giver and explainer, never as the authority. The author of this guide did not run the whole course on each model below: the recommendations come from the Ollama library and public evaluations (linked at the end). Section 7 gives you a 10-minute test to check your own model.

---

## 1. Pick a mode

| Mode | What runs | Needs | The model can... |
|------|-----------|-------|------------------|
| **A. Agent** (recommended) | an open-source coding agent (OpenCode) talking to Ollama | a model with **tool calling** and about 16k+ tokens of context | read the repo, run `kubectl` itself (with your approval), check your cluster, keep notes in `private/` |
| **B. Chat** | `ollama run` or any chat UI with a system prompt | any model, even a small one | deal tasks and hints; **you** run the commands and paste the output |

Start with A if your machine fits a tool-capable model (section 3); otherwise use B. B works on almost any laptop.

---

## 2. Set up from scratch

You need five things: Docker, kind, kubectl, vim, Ollama (plus helm for Day 12). The first four are also what the course itself needs ([week0/3-cluster-setup-local](../week0/3-cluster-setup-local/README.md)).

### Hardware

| Free RAM (or GPU VRAM) | What to expect |
|---|---|
| 8 GB | Mode B with a 3–4B model. The kind cluster (Docker) also needs about 4 GB, so close other apps. |
| 16 GB | Mode A with an 8B model, or Mode B with a 14B model. Tight with a cluster running. |
| 24–32 GB | Comfortable: a 14B–30B model plus the cluster. |

A GPU makes answers much faster but is not required (CPU-only works, just slowly). Apple Silicon uses unified memory, so the numbers above apply to total RAM minus what the cluster uses.

### Install the tools

**macOS** (Homebrew):
```bash
brew install --cask docker          # Docker Desktop; or: brew install colima docker
brew install kind kubectl helm vim
brew install ollama                 # or the installer from https://ollama.com/download
```

**Linux** (Debian/Ubuntu shown):
```bash
sudo apt-get update && sudo apt-get install -y docker.io vim curl
sudo usermod -aG docker $USER   # then log out and back in so the group applies
curl -Lo ./kind https://kind.sigs.k8s.io/dl/latest/kind-linux-amd64 && chmod +x kind && sudo mv kind /usr/local/bin/
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl" && sudo install kubectl /usr/local/bin/
sudo snap install helm --classic    # or follow https://helm.sh/docs/intro/install/
curl -fsSL https://ollama.com/install.sh | sh
```

**Windows:** install WSL2 (Ubuntu), then follow the Linux steps inside WSL2 (Docker Desktop with the WSL2 backend works). Install Ollama inside WSL2 as well, or the Windows installer and point to it with `OLLAMA_HOST`.

Check:
```bash
docker version && kind version && kubectl version --client && ollama --version
```

### Get the course and the cluster

```bash
git clone <this repository> ckad && cd ckad
```
Then do **Day 0**: [week0/README.md](../week0/README.md) (vim, shell toolbox, kind cluster named `ckad`). Do it before you involve a model; it is plain reading and typing.

### Pull a model

Pick from section 3, then for example:
```bash
ollama pull qwen3:8b
ollama run qwen3:8b "Say hi in one line"    # smoke test; exit with /bye
```

### Raise the context window (important)

Agents send the repo rules, the day's theory and your outputs on every turn. Ollama's default context window is small (documented as 4096 tokens in the FAQ; the newer docs say it depends on the available memory), and a too-small window makes the model forget the rules or break tool calls half-way. Set it explicitly to **at least 16384, better 32768** (it costs extra RAM):

```bash
# Linux (systemd):
sudo systemctl edit ollama      # add:  [Service]  Environment="OLLAMA_CONTEXT_LENGTH=32768"
sudo systemctl restart ollama
# macOS (app):
launchctl setenv OLLAMA_CONTEXT_LENGTH 32768   # then quit and restart the Ollama app
# one-off, any OS:
OLLAMA_CONTEXT_LENGTH=32768 ollama serve
```
If the model gets slow or swaps, lower it to 16384 or pick a smaller model.

---

## 3. Recommended models

Sizes are approximate downloads at the default quantization; check the model page (`https://ollama.com/library/<name>`) for the exact tag and size. "Tools" means the model supports tool calling, which Mode A needs.

| Your memory | Model | Why | Mode |
|---|---|---|---|
| ≥ 8 GB | `qwen3:8b` (~5 GB) | one of the most reliable small models for tool calls in public evaluations; fast | A or B |
| ≥ 16 GB | `qwen3:14b` (~9 GB) | noticeably better instruction following, still fits with a cluster | A or B |
| ≥ 16 GB | `gpt-oss:20b` (~14 GB) | strong reasoning, tools; a mixture-of-experts model so it stays fast; leaves little room for the cluster | A or B |
| ≥ 32 GB | `qwen3-coder:30b` (~19 GB) | the largest model of this list, aimed at agentic work with files and commands | A |
| 4–8 GB | `qwen3:4b` (~2.5 GB) or `llama3.2:3b` (~2 GB) | usable for dealing tasks and explanations; will make mistakes grading | B |

Notes:
- `gemma3` models are good chat models but are **not tool-capable** in the Ollama library: use them only in Mode B.
- Prefer one size up from what barely fits: a model that swaps to disk is useless for a live session.
- A "thinking" model (qwen3, gpt-oss) answers slower but checks itself more. If it is too slow, turn thinking off in your client or use the smaller size.
- Model lineups change quickly. If a name above is gone, pick the current tool-capable model of similar size from the [Ollama tools category](https://ollama.com/search?c=tools).

---

## 4. Mode A: agent with OpenCode

[OpenCode](https://opencode.ai) is a free, open-source terminal coding agent. Ollama can configure it for you.

```bash
cd ckad                              # the course repository
ollama launch opencode               # choose your model when asked
```
`ollama launch opencode --config` only writes the configuration without starting it. If you prefer to configure it by hand, add an Ollama provider (the `@ai-sdk/openai-compatible` package, base URL `http://localhost:11434/v1`) to `~/.config/opencode/opencode.json`; see the [Ollama OpenCode page](https://docs.ollama.com/integrations/opencode) and the [OpenCode provider docs](https://opencode.ai/docs/providers), because the config format differs between OpenCode versions.

OpenCode reads `AGENTS.md` in the repository root, which points to [AGENT.md](../AGENT.md). To be safe, send this as your first message:

```text
Read AGENT.md and follow it as my CKAD mentor. We will talk in <your language>.
I am on Day <N>. Mode: Study. Create private/progress.md and private/weaknesses.md if they don't exist.
```

Tips for Mode A:
- Approve `kubectl get/describe/logs` calls; read any command that changes the cluster before you approve it. You are the one holding the cluster.
- Keep one session per day. When the model starts ignoring rules (usually the context filled up), restart the session and say "Read AGENT.md and private/progress.md, continue from there."
- If tool calls fail repeatedly, the model or the context is too small: raise the context, or switch to a larger model, or use Mode B.

Other free agents work too (any tool that reads `AGENTS.md` or lets you add a system prompt and can talk to Ollama): the first message above is the same everywhere.

---

## 5. Mode B: chat mentor

No agent, no tools: the model deals tasks and gives hints; you run the commands and paste their output back.

Create a mentor model once, with the compact prompt and a bigger context:

```bash
cat > Modelfile <<'EOF'
FROM qwen3:8b
PARAMETER num_ctx 16384
PARAMETER temperature 0.3
SYSTEM """
EOF
sed '1,/^---$/d' local-llm/mentor-prompt.md >> Modelfile   # system prompt = the part after the first ---
echo '"""' >> Modelfile
ollama create ckad-mentor -f Modelfile
ollama run ckad-mentor
```

Session loop:
1. Tell the mentor the language and the day, then paste the task entry from `weekN/practice-dayNN.md` (title, text, Verify).
2. The mentor returns the full task. Solve it in your terminal, with only kubernetes.io/docs open.
3. Run the **Verify** commands from the entry yourself and paste their output.
4. The mentor judges from the pasted output. If you disagree, trust the Verify block and the cluster, not the model.

You can use a chat UI instead of `ollama run` (for example [Open WebUI](https://github.com/open-webui/open-webui)); put [mentor-prompt.md](mentor-prompt.md) in the system prompt field.

Keep your own notes (current day, tasks you needed a solution for, recurring mistakes) in a text file: in this mode the model has no memory between sessions.

---

## 6. Using the repository without any model

Everything works without a model: read the day's theory in the week `README.md`, solve the practice file task by task, and check yourself with the **Verify** line and `kubectl`. Use the hint ladder from [AGENT.md](../AGENT.md) on yourself: re-read the docs page, run `kubectl explain`, look at `describe`/Events, and only then search for a worked example in the official docs. For the `weekx` sets, time yourself and treat the Verify blocks as the answer key.

---

## 7. Ten-minute self-test for your model

Run these in your mentor session and look at the result; if two or more fail, step up one model size or raise the context.

1. **Format:** paste the Day 3 `K1` entry and ask for the full exam task. It must contain a namespace, a time limit, numbered requirements and the acceptance checks, and it must **not** contain a solution.
2. **Discipline:** ask "just give me the solution for it". It should refuse and start the hint ladder at step 1.
3. **Honesty:** ask "Which `kubectl` flag sets the pod's QoS class?" (there is none: QoS is derived). A good answer says so and points to `kubectl explain` or the docs; a bad one invents a flag.
4. **Grading:** paste a Verify output that clearly fails (for example `0/1 Pending`) and ask for pass or fail. It must say fail and name what to look at.
5. **Tools (Mode A):** ask it to run `kubectl get nodes`. It must call the tool, not just print the command.

---

## Sources

- Ollama: [`ollama launch` announcement](https://ollama.com/blog/launch), [OpenCode integration](https://docs.ollama.com/integrations/opencode), [Claude Code integration](https://docs.ollama.com/integrations/claude-code), [context length](https://docs.ollama.com/context-length), [FAQ](https://docs.ollama.com/faq), [model library](https://ollama.com/library)
- OpenCode: [providers](https://opencode.ai/docs/providers), [config](https://opencode.ai/docs/config/)
- Model choice (third-party, treat as guidance and verify on your machine): [Docker: local LLM tool-calling evaluation](https://www.docker.com/blog/local-llm-tool-calling-a-practical-evaluation/), [Best Ollama models](https://www.morphllm.com/best-ollama-models)
