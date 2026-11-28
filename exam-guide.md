# Exam Guide: Logistics and What It Is Really Like

Practical notes from a student who passed the CKAD after this program. They answer the organisational questions the curriculum does not: booking, the room, the proctoring session, the exam environment. They are one person's experience, not rules: **the Linux Foundation candidate handbook and the exam page win** if anything differs (links in [references.md](references.md)). Re-read them a week before you book, because proctoring rules and exam hosts change.

---

## Before the exam

**Registration and booking**
- As reported by one student, the purchase included **two exam registrations** (the first attempt and one free retake) and the killer.sh simulator sessions ([ROADMAP.md](ROADMAP.md#exam-snapshot-2026)).
- The appointment was made about **1.5 weeks ahead**, and free slots started from **the next day**. You do not need to book months in advance, but book as soon as your plan has a realistic last day: the second killer.sh session and the exam date should be close.

**Equipment and room**
- A **laptop with its built-in camera was enough**; a phone camera was not required.
- You need a quiet **room with a door**, a desk, a stable internet connection and a charger.
- Practise on the screen you will take the exam on (see "The interface").

**Identity document**
- The ID was **uploaded during the test (system check) session**. It was not checked again at the start of the exam. Do the system check early, not on exam day.

**The room check**
- The proctor checks the room, the desk and **under the desk**. Remove everything that is not needed: the author put all extra things on a windowsill a few metres from the desk.

**Allowed on the desk**
- A laptop and its charger, and **water in a transparent glass**.
- **Not allowed:** a second monitor, paper and notes.
- **Breaks:** three were offered. The author used none and sat the whole exam in one go; decide in advance, and read the handbook for how breaks work.

---

## The exam

**Start**
- **15–20 minutes** went on the proctor's room and desk check before the timer began. Log in 10–15 minutes before the slot.

**The interface**
- Looks and works like the killer.sh simulator (a task panel next to a terminal), but there is **less vertical space** than on killer.sh. On a 13-inch laptop everything felt large and clumsy, and the author did not find browser zoom-out. Practise with a small terminal font, and consider an exam on a larger screen only if the handbook allows it.

**Environment on the hosts**
- Each task runs on **its own host**, reached with `ssh` (like killer.sh). Settings from one host do not carry over: be ready to do the 30-second bootstrap on each host ([week0/3-cluster-setup-local](week0/3-cluster-setup-local/README.md)).
- Available and working: `k` (alias for kubectl) with completion, `vim`, `yq` with completion. **Copy and paste worked** in the terminal.
- `tmux`, `jq` and `helm` were not needed in the author's attempt (whether they were installed is unknown); do not build your workflow on them.
- **`docker` and `podman` were both installed** and you could use either (killer.sh has only Docker). That is why container-image tasks are in the course ([Day 20](week4/README.md)): the exam had one.

**Documentation**
- A browser tab lists the allowed documentation for **each exam**: you choose your exam and see the allowed base URLs. **kubernetes.io/docs** worked as expected. Practise finding things there, not in memory.

**Tasks**
- **17 tasks** in the author's attempt (the range is about 15–20). Each task states its host and the context to use.
- **Difficulty is comparable to killer.sh**, so the simulator is a fair rehearsal for the real thing.
- **The container-image task:** build an image **with a given tag** and **export it** (save to a file). Know `build -t`, `save -o`/`load -i` by heart, with Docker or Podman ([Day 20](week4/README.md)).
- The author worked through the tasks **in order, one after another**, without a flag-and-return strategy, and passed, with **about 10 minutes left** for re-checking at the end. Plan for that last 10 minutes: re-verify the tasks you were least sure about. A flag-and-return strategy still helps if one task eats time: do not spend 20 minutes on a task worth a few points.

---

## After the exam

- The result came by **email about 22 hours** after the exam. The author passed. The score breakdown is not included yet; check the Linux Foundation portal.
- The second registration is a free retake, so the first attempt is allowed to be an honest attempt, not a perfect one.

---

## What the preparation looked like

- The program in this repository was judged complete: "everything is in its place" and almost every topic was useful on the exam, including the containers day.
- What to rehearse until it is automatic, from the above: the 30-second bootstrap on a fresh host, `ssh` between hosts, `kubectl explain` for fields, finding pages on kubernetes.io/docs, and verifying every task with a command before moving on.
