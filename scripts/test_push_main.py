import fcntl
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
# The fake ci_checks.sh: one line a run in $CHECK_LOG naming the checks asked for, a command run
# meanwhile ($DURING), red when the commit holds bad.txt.
CHECKS = 'echo "run $*" >> "$CHECK_LOG"\neval "${DURING:-}"\ncd "$(dirname "$0")/.." && [ ! -e bad.txt ] || { echo bad.txt is bad; exit 1; }\n'


class PushMainTests(unittest.TestCase):
    """The real push_main.py and the real pre-push hook, on a temp bare repo standing in for GitHub."""

    @classmethod
    def setUpClass(cls):
        """GitHub and a clone with the hook installed, made once and copied for each test."""
        tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(tmp.cleanup)
        made = cls("main")
        made.tmp = Path(tmp.name).resolve() / "made"
        made.tmp.mkdir()
        made.make()
        cls.made, cls.old = made.tmp, made.old

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = Path(tmp.name).resolve() / "t"
        shutil.copytree(self.made, self.tmp)
        self.point()
        self.git(self.repo, "remote", "set-url", "origin", str(self.tmp / "origin.git"))

    def make(self):
        (self.tmp / "bin").mkdir()
        self.script("bin/npm", "mkdir -p node_modules\n")
        (self.tmp / "gitconfig").write_text("[user]\nname = t\nemail = t@t\n[init]\ndefaultBranch = main\n")
        self.point()
        self.git(self.tmp, "init", "-q", "--bare", "origin.git")
        self.git(self.tmp, "clone", "-q", str(self.tmp / "origin.git"), "repo")
        self.commit(self.repo, {"scripts/ci_checks.sh": CHECKS, "supabase/tests/package.json": "{}",
                                "App.swift": "0", "notes.txt": "0"}, "before the script")
        self.git(self.repo, "push", "-q", "origin", "HEAD:main")
        self.old = self.main()
        for name in ("install-git-hooks.sh", "push_main.py"):
            shutil.copy(HERE / name, self.repo / "scripts" / name)
        self.commit(self.repo, {}, "the script")
        self.git(self.repo, "push", "-q", "origin", "HEAD:main")
        subprocess.run(["bash", "scripts/install-git-hooks.sh"], cwd=self.repo, env=self.env, check=True,
                       stdout=subprocess.DEVNULL)
        self.git(self.repo, "switch", "-q", "--detach")

    def point(self):
        # No GIT_DIR and friends (a hook's would aim every git call here at the real repo, 2026-11-02),
        # no hooks but the ones installed here, and no cache or lock but these.
        self.env = {k: v for k, v in os.environ.items() if not k.startswith(("GIT_", "BP_"))}
        self.env.update(HOME=str(self.tmp), PATH=f"{self.tmp / 'bin'}{os.pathsep}{os.environ['PATH']}",
                        GIT_CONFIG_GLOBAL=str(self.tmp / "gitconfig"), GIT_CONFIG_NOSYSTEM="1",
                        BP_PUSH_LOCK=str(self.tmp / "push.lock"), CHECK_LOG=str(self.tmp / "checks.log"))
        self.repo = self.tmp / "repo"

    def script(self, path, body):
        (self.tmp / path).write_text("#!/bin/bash\n" + body)
        (self.tmp / path).chmod(0o755)

    def git(self, cwd, *args):
        out = subprocess.run(["git", *args], cwd=cwd, env=self.env, capture_output=True, text=True)
        self.assertEqual(out.returncode, 0, f"git {args}: {out.stderr}")
        return out.stdout.strip()

    def commit(self, cwd, files, message):
        for path, text in files.items():
            (cwd / path).parent.mkdir(parents=True, exist_ok=True)
            (cwd / path).write_text(text)
        self.git(cwd, "add", "-A")
        self.git(cwd, "commit", "-q", "-m", message)
        return self.git(cwd, "rev-parse", "HEAD")

    def worktree(self, name, files, start="origin/main"):
        """A worktree on feat/<name> with one commit."""
        self.git(self.repo, "worktree", "add", "-q", "-b", f"feat/{name}", str(self.tmp / name), start)
        self.commit(self.tmp / name, files, f"{name} work")
        return self.tmp / name

    def cloud(self, files, message="cloud work", days=0):
        """A push from elsewhere (the morning job): no hooks, no line. `days`: how old its commit is."""
        path = self.tmp / "cloud"
        if not path.exists():
            self.git(self.tmp, "clone", "-q", "origin.git", "cloud")
        self.git(path, "pull", "-q", "--ff-only")
        self.env["GIT_COMMITTER_DATE"] = time.strftime("%Y-%m-%dT%H:%M:%S", time.localtime(time.time() - days * 86400))
        sha = self.commit(path, files, message)
        del self.env["GIT_COMMITTER_DATE"]
        self.git(path, "push", "-q", "origin", "HEAD:main")
        return sha

    def main(self):
        return self.git(self.tmp / "origin.git", "rev-parse", "main")

    def start(self, cwd, **env):
        return subprocess.Popen([sys.executable, "scripts/push_main.py"], cwd=cwd, env={**self.env, **env}, text=True,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)

    def push(self, cwd, **env):
        """Runs push_main.py: its exit code, all it printed, and the last line."""
        run = self.start(cwd, **env)
        out = run.communicate(timeout=300)[0]
        return run.returncode, out, out.strip().splitlines()[-1]

    def test_two_at_once_both_land_the_second_on_the_first(self):
        runs = [self.start(self.worktree(n, {f"{n}.txt": n}), DURING="sleep 1") for n in ("a", "b")]
        outs = [r.communicate(timeout=300)[0] for r in runs]
        self.assertEqual([r.returncode for r in runs], [0, 0], outs)
        shas = [self.git(self.tmp / n, "rev-parse", "HEAD") for n in ("a", "b")]
        self.assertIn(self.main(), shas)
        first = shas[1 - shas.index(self.main())]
        self.git(self.tmp / "origin.git", "merge-base", "--is-ancestor", first, "main")
        self.assertNotIn("starting again", "".join(outs))  # no push was refused
        self.assertEqual(self.checks(), 2)  # each ran its checks once

    def bare(self, cwd, *args):
        return subprocess.run(["git", "push", "origin", *(args or ["HEAD:main"])], cwd=cwd, env=self.env,
                              capture_output=True, text=True)

    def checks(self):
        log = self.tmp / "checks.log"
        return len(log.read_text().splitlines()) if log.exists() else 0

    def test_a_bare_push_is_refused_with_the_command(self):
        before, a = self.main(), self.worktree("a", {"a.txt": "a"})
        out = self.bare(a)
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("python3 scripts/push_main.py", out.stderr)
        self.assertEqual((self.main(), self.checks()), (before, 0))
        self.assertEqual(self.bare(a, "HEAD:feat/a").returncode, 0)  # any other branch: no line

    def test_an_old_branchs_push_runs_the_checks_as_today(self):
        self.git(self.tmp / "origin.git", "update-ref", "refs/heads/main", self.old)
        bad = self.worktree("bad", {"bad.txt": "b"}, self.old)
        out = self.bare(bad)
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("bad.txt is bad", out.stderr)
        os.remove(re.search(r"Full log: (\S+\.log)", out.stderr)[1])
        self.assertEqual((self.main(), self.checks()), (self.old, 1))
        a = self.worktree("a", {"a.txt": "a"}, self.old)
        out = self.bare(a)
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertEqual((self.main(), self.checks()), (self.git(a, "rev-parse", "HEAD"), 2))

    def head(self, cwd):
        return self.git(cwd, "rev-parse", "HEAD")

    def stopped(self, cwd, code, *words, checks=0, **env):
        """Runs push_main.py, which must exit with code, leave main alone and the worktree clean."""
        before = self.main()
        got, out, last = self.push(cwd, **env)
        self.assertEqual((got, self.main(), self.checks()), (code, before, checks), out)
        self.assertEqual(self.git(cwd, "status", "--porcelain"), "")
        for word in words:
            self.assertIn(word, out)
        self.assertRegex(last, "run this again|xc.sh test")  # every stop's last line says what to do
        return out

    def test_uncommitted_changes_are_refused(self):
        a, before = self.worktree("a", {"a.txt": "a"}), self.main()
        for name in ("a.txt", "new.txt"):  # changed, and never added: each would be left out of the push
            (a / name).write_text("changed")
            code, out, last = self.push(a)
            self.assertEqual((code, self.main()), (2, before), out)
            self.assertIn(name, out)
            self.assertIn("Commit them", last)
            self.git(a, "stash", "-q", "-u")

    def test_a_worktree_on_no_branch_or_mid_merge_is_refused(self):
        a = self.worktree("a", {"a.txt": "a"})
        self.git(a, "switch", "-q", "--detach")
        self.assertEqual(self.push(a)[0], 2)
        self.git(a, "switch", "-q", "feat/a")
        self.cloud({"b.txt": "b"})
        self.git(a, "fetch", "-q")
        self.git(a, "merge", "-q", "--no-commit", "--no-ff", "origin/main")
        self.git(a, "rm", "-q", "-f", "b.txt")  # nothing left to see in git status, the merge still open
        self.assertEqual(self.git(a, "status", "--porcelain"), "")
        code, out, _ = self.push(a)
        self.assertEqual(code, 2, out)
        self.git(a, "rev-parse", "MERGE_HEAD")  # and not thrown away

    def test_a_branch_the_session_did_not_start_on_is_refused(self):
        a = self.worktree("a", {"a.txt": "a"})
        started = Path(self.git(a, "rev-parse", "--path-format=absolute", "--git-path", "bp-session-branch"))
        started.write_text("feat/other\n")
        code, out, _ = self.push(a)
        self.assertEqual(code, 2, out)
        self.assertIn("feat/other", out)
        started.write_text("feat/a\n")
        self.assertEqual(self.push(a)[0], 0)

    def test_a_conflict_is_undone_and_named(self):
        a = self.worktree("a", {"notes.txt": "ours"})
        self.cloud({"notes.txt": "theirs"})
        head = self.head(a)
        out = self.stopped(a, 4, "notes.txt")
        self.assertEqual(self.head(a), head)
        self.assertIn("xc.sh test", out.strip().splitlines()[-1])  # resolved by hand, app code is untested

    def test_a_conflict_in_a_name_with_spaces_and_accents_prints_it_as_it_is(self):
        name = "a b \u00e9.txt"
        a = self.worktree("a", {name: "ours"})
        self.cloud({name: "theirs"})
        self.stopped(a, 4, f"conflicts in {name}.")

    def test_app_code_on_both_sides_stops_merged(self):
        for ours, theirs in (({"App.swift": "1"}, {"Other.swift": "1"}),
                             ({"A/Assets.xcassets/i.imageset/Contents.json": "1"}, {"A.xcodeproj/project.pbxproj": "1"})):
            name = "a" if "App.swift" in ours else "b"
            a, new = self.worktree(name, ours), self.cloud(theirs)
            self.stopped(a, 5, "app code", new[:7], "xc.sh test", checks=self.checks())
            self.git(a, "merge-base", "--is-ancestor", new, "HEAD")  # merged, to be tested
            self.assertEqual(self.push(a)[0], 0)  # tested, so run again: it lands
            self.assertEqual(self.main(), self.head(a))

    def test_data_lands_beside_new_app_code(self):
        a, new = self.worktree("a", {"supabase/migrations/1.sql": "1"}), self.cloud({"App.swift": "1"})
        code, out, _ = self.push(a)
        self.assertEqual((code, self.main()), (0, self.head(a)), out)
        self.git(a, "merge-base", "--is-ancestor", new, "HEAD")

    def test_a_failed_check_is_not_pushed(self):
        a = self.worktree("a", {"bad.txt": "b"})
        out = self.stopped(a, 6, "bad.txt is bad", checks=1)
        log = next(w for w in out.split() if w.startswith("/tmp/bp-push-check")).rstrip(":")
        self.assertIn("bad.txt is bad", Path(log).read_text())
        os.remove(log)
        self.assertNotEqual(self.bare(a).returncode, 0)  # nor recorded as passed

    def ran(self):
        """The checks the last run asked for."""
        return (self.tmp / "checks.log").read_text().splitlines()[-1].split()[1:]

    def test_only_a_check_whose_files_changed_runs_and_a_failed_one_never_counts(self):
        everything = ["rules", "functions", "db", "registry"]
        self.assertEqual(self.push(self.worktree("a", {"App.swift": "1"}))[0], 0)
        self.assertEqual(self.ran(), everything)  # nothing passed yet on this Mac
        self.assertEqual(self.push(self.worktree("b", {"App.swift": "2"}))[0], 0)
        self.assertEqual(self.ran(), ["rules"])  # a UI change: supabase/ and sources/ passed as they are
        self.assertEqual(self.push(self.worktree("c", {"supabase/migrations/1.sql": "1"}))[0], 0)
        self.assertEqual(self.ran(), ["rules", "db", "registry"])  # supabase/functions is the same
        self.assertEqual(self.push(self.worktree("d", {"sources/x.md": "1"}))[0], 0)
        self.assertEqual(self.ran(), ["rules", "db", "registry"])  # the database stories read sources/ too
        self.assertEqual(self.push(self.worktree("e", {"supabase/functions/f/index.ts": "1"}))[0], 0)
        self.assertEqual(self.ran(), everything)
        self.assertEqual(self.push(self.worktree("f", {"BlockParty/Backend/Interests.swift": "1"}))[0], 0)
        self.assertEqual(self.ran(), ["rules", "registry"])  # write_judged.py reads the Interests
        self.assertEqual(self.push(self.worktree("g", {"scripts/ci_checks.sh": CHECKS + "\n"}))[0], 0)
        self.assertEqual(self.ran(), everything)  # every check reads ci_checks.sh
        bad = self.worktree("bad", {"supabase/migrations/2.sql": "2", "bad.txt": "b"})
        self.stopped(bad, 6, "bad.txt is bad", checks=self.checks() + 1)
        self.git(bad, "rm", "-q", "bad.txt")
        self.git(bad, "commit", "-q", "-m", "fixed")
        self.assertEqual(self.push(bad)[0], 0)
        self.assertEqual(self.ran(), ["rules", "db", "registry"])  # the red run passed none of them

    def test_a_commit_whose_every_check_passed_on_the_same_files_runs_none(self):
        a = self.worktree("a", {"a.txt": "a"})
        self.git(self.tmp, "clone", "-q", "origin.git", "late")
        # Main moves during the checks by a commit that changes no file: the merge is a new commit on
        # the same files, so the second try pushes it with no second run.
        late = f"cd {self.tmp}/late && [ ! -e moved ] && touch moved && git commit -q --allow-empty -m late && git push -q; cd - >/dev/null"
        code, out, _ = self.push(a, DURING=late)
        self.assertEqual((code, self.main(), self.checks()), (0, self.head(a), 1), out)
        self.assertIn("starting again", out)
        self.assertIn("every check passed before on the same files", out)

    def fake_push(self, body):
        """Every later git push runs body, with $REAL as git itself; any other git command is git's."""
        self.script("bin/git", f'REAL={shutil.which("git", path=os.environ["PATH"])}\n'
                    f'for a in "$@"; do [ "$a" = push ] && {{ {body}; }}; done\nexec "$REAL" "$@"\n')

    def test_a_push_that_lands_nothing_is_a_failure(self):
        a = self.worktree("a", {"a.txt": "a"})
        self.fake_push("exit 0")  # 2026-11-14: exit 0, "checks passed", and GitHub had nothing
        self.stopped(a, 7, "GitHub's main is still", checks=1)
        (self.tmp / "bin/git").unlink()
        self.assertEqual(self.push(a)[0], 0)
        self.assertEqual((self.main(), self.checks()), (self.head(a), 1))  # it passed already, so no second run

    def test_a_push_the_server_refuses_is_a_failure_with_its_words(self):
        a = self.worktree("a", {"a.txt": "a"})
        hook = self.tmp / "origin.git/hooks/pre-receive"
        hook.write_text("#!/bin/sh\necho no thanks >&2\nexit 1\n")
        hook.chmod(0o755)
        self.stopped(a, 7, "no thanks", checks=1)

    def test_a_connection_lost_after_landing_is_landed(self):
        a = self.worktree("a", {"a.txt": "a"})
        self.fake_push('"$REAL" "$@"; exit 1')
        code, out, _ = self.push(a)
        self.assertEqual((code, self.main()), (0, self.head(a)), out)

    def test_github_out_of_reach_is_a_failure(self):
        a = self.worktree("a", {"a.txt": "a"})
        self.git(a, "remote", "set-url", "origin", str(self.tmp / "gone.git"))
        self.stopped(a, 7, "gone.git")

    def test_main_moving_meanwhile_starts_again(self):
        a = self.worktree("a", {"a.txt": "a"})
        self.git(self.tmp, "clone", "-q", "origin.git", "late")
        late = f"cd {self.tmp}/late && [ ! -e c.txt ] && echo c > c.txt && git add c.txt && git commit -qm late && git push -q; cd - >/dev/null"
        code, out, _ = self.push(a, DURING=late)
        self.assertEqual((code, self.main(), self.checks()), (0, self.head(a), 2), out)
        self.git(a, "cat-file", "-e", "HEAD:c.txt")

    def test_main_that_keeps_moving_is_given_up_after_two_more_tries(self):
        a = self.worktree("a", {"a.txt": "a"})
        self.git(self.tmp, "clone", "-q", "origin.git", "late")
        # A new file each time: on the same files the rules check would not run again, nor move main.
        late = f"cd {self.tmp}/late && f=late-$RANDOM && date > $f && git add $f && git commit -qm late && git push -q origin HEAD:main; cd - >/dev/null"
        code, out, last = self.push(a, DURING=late)
        self.assertEqual((code, self.checks()), (8, 3), out)
        self.assertIn("run this again", last)
        self.assertEqual(self.main(), self.head(self.tmp / "late"))

    def test_a_chat_in_line_hears_who_has_the_turn_once_and_gives_up(self):
        a, b = self.worktree("a", {"a.txt": "a"}), self.worktree("b", {"b.txt": "b"})
        done = self.tmp / "done"
        holder = self.start(a, DURING=f"until [ -e {done} ]; do sleep 0.05; done")
        while not self.checks():
            time.sleep(0.05)
        out = self.stopped(b, 3, "feat/a", str(a), str(holder.pid), checks=1, BP_PUSH_WAIT="1")
        self.assertEqual(out.count("waiting"), 1, out)
        done.touch()
        self.assertEqual(holder.wait(300), 0)
        holder.stdout.close()

    def test_a_worktree_moved_to_another_branch_while_in_line_is_refused(self):
        a = self.worktree("a", {"a.txt": "a"})
        with open(self.env["BP_PUSH_LOCK"], "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            run = self.start(a)
            self.assertIn("waiting", run.stdout.readline())
            self.git(a, "switch", "-q", "-c", "feat/other")
        out = run.communicate(timeout=300)[0]
        self.assertEqual((run.returncode, self.checks()), (2, 0), out)

    def test_the_connection_opens_after_the_checks_with_keep_alives(self):
        a = self.worktree("a", {"a.txt": "a"})
        self.script("bin/ssh", 'echo "ssh $*" >> "$CHECK_LOG"\neval "${@: -1}"\n')
        self.git(a, "remote", "set-url", "origin", f"t@github:{self.tmp}/origin.git")
        code, out, _ = self.push(a, GIT_SSH_VARIANT="ssh")
        self.assertEqual((code, self.main()), (0, self.head(a)), out)
        log = (self.tmp / "checks.log").read_text().splitlines()
        pushes = [n for n, line in enumerate(log) if "git-receive-pack" in line]
        self.assertEqual(len(pushes), 1, log)
        self.assertGreater(pushes[0], next(n for n, line in enumerate(log) if line.startswith("run")))
        self.assertIn("ServerAliveInterval=15", log[pushes[0]])

    def test_landed_moves_local_main_and_says_the_commit(self):
        a = self.worktree("a", {"a.txt": "a"})
        code, out, last = self.push(a)
        self.assertEqual((code, self.git(self.repo, "rev-parse", "main")), (0, self.main()), out)
        self.assertIn(self.main()[:7], last)
        code, out, last = self.push(a)  # nothing left to push
        self.assertEqual((code, self.checks()), (0, 1), out)
        self.assertIn("already on main", last)

    def test_a_local_main_with_work_of_its_own_keeps_it(self):
        self.git(self.repo, "switch", "-q", "main")
        theirs = self.commit(self.repo, {"c.txt": "c"}, "not on GitHub")
        self.git(self.repo, "switch", "-q", "--detach")
        a = self.worktree("a", {"a.txt": "a"})
        code, out, _ = self.push(a)
        self.assertEqual((code, self.git(self.repo, "rev-parse", "main")), (0, theirs), out)
        self.assertIn("local main", out)

    def test_a_lock_that_cannot_be_written_is_a_stop(self):
        a = self.worktree("a", {"a.txt": "a"})
        lock = self.tmp / "push.lock"
        lock.touch(0o444)
        out = self.stopped(a, 2, str(lock))
        self.assertNotIn("Traceback", out)
        lock.unlink()
        self.assertEqual(self.push(a)[0], 0)

    def test_a_passed_record_that_cannot_be_written_stops_before_the_checks(self):
        a = self.worktree("a", {"a.txt": "a"})
        passed = self.tmp / "Library/Caches/bp-ci/passed"
        passed.parent.mkdir(parents=True, exist_ok=True)
        passed.touch()
        for mode in (0o444, 0o000):
            passed.chmod(mode)
            out = self.stopped(a, 2, str(passed))
            self.assertNotIn("Traceback", out)
        passed.chmod(0o644)
        self.assertEqual(self.push(a)[0], 0)

    def test_a_passed_record_lost_during_the_checks_is_a_stop(self):
        a = self.worktree("a", {"a.txt": "a"})
        passed = self.tmp / "Library/Caches/bp-ci/passed"
        out = self.stopped(a, 2, str(passed), checks=1, DURING=f"chmod 444 {passed}")
        self.assertNotIn("Traceback", out)

    def test_a_change_to_a_promise_that_exists_needs_jesses_dated_words(self):
        promise = "supabase/promises/schools-and-teams/own-games.sql"
        self.cloud({promise: "-- Promise: A school page shows only its own games.\n"})
        # A new Promise is anyone's to add; one that main holds is Jesse's to loosen or remove.
        new = self.worktree("new", {"supabase/promises/schools-and-teams/logo-file.sql": "-- Promise: new\n"})
        self.assertEqual(self.push(new)[0], 0)
        edit = self.worktree("edit", {promise: "-- Promise: A school page shows mostly its own games.\n"})
        # The refusal says what to write. The one check run: the new Promise's.
        out = self.stopped(edit, 6, promise, 'Jesse, <YYYY-MM-DD>: "<his words', checks=1)
        self.assertNotIn("Traceback", out)
        gone = self.worktree("gone", {"gone.txt": "g"})
        self.git(gone, "rm", "-q", promise)
        self.git(gone, "commit", "-q", "-m", "chore: drop a Promise (Jesse, 2026-12-29)")  # a date and no words of his
        self.stopped(gone, 6, promise, checks=1)
        # His words and their day are one line of the commit's body: not the subject, not two lines, not a word or two.
        for thin in ('fix: the school page Promise "mostly is fine for co-ops" Jesse, 2026-12-29',
                     'fix: the school page Promise\n\nJesse, 2026-12-29: "ok"',
                     'fix: the school page Promise\n\n"mostly is fine for co-ops"\nsaid on a call. Jesse, 2026-12-29'):
            self.git(edit, "commit", "-q", "--amend", "-m", thin)
            self.stopped(edit, 6, promise, checks=1)
        self.git(edit, "commit", "-q", "--amend", "-m",
                 'fix: the school page Promise\n\nJesse, 2026-12-29: "mostly is fine for co-ops"')
        self.assertEqual((self.push(edit)[0], self.main()), (0, self.head(edit)))

    def test_the_department_loops_line_lets_through_only_its_own_promise_on_trial(self):
        # What the loop's landing lets through (BP app loop_night.py), read here from main's history, not from the
        # line alone: a Promise the loop itself added to main at most 3 nights ago.
        folder, line = "supabase/promises/schools-and-teams/", "Department-loop: row"
        self.cloud({folder + "own-games.sql": "-- Promise: a\n"}, "feat: a chat's Promise")
        self.cloud({folder + "old.sql": "-- Promise: a\n"}, f"feat: a Promise\n\n{line} 7", days=4)
        self.cloud({folder + "young.sql": "-- Promise: a\n"}, f"feat: a Promise\n\n{line} 8", days=3)
        self.git(self.repo, "fetch", "-q", "origin")
        for name, why in (("own-games", "the Department loop did not add it"), ("old", "its trial of 3 nights ended")):
            wt = self.worktree(name, {folder + f"{name}.sql": "-- Promise: b\n"})
            self.git(wt, "commit", "-q", "--amend", "-m", f"fix: a Promise said too much\n\n{line} 12")
            self.stopped(wt, 6, folder + f"{name}.sql", why)
        wt = self.worktree("young", {folder + "young.sql": "-- Promise: b\n"})
        self.git(wt, "commit", "-q", "--amend", "-m", f"fix: a Promise on trial said too much\n\n{line} 12")
        self.assertEqual((self.push(wt)[0], self.main()), (0, self.head(wt)))

    def test_works_from_a_branch_whose_folder_is_not_the_top(self):
        a = self.worktree("a", {"a.txt": "a"})
        run = subprocess.run([sys.executable, "push_main.py"], cwd=a / "scripts", env=self.env, capture_output=True)
        self.assertEqual((run.returncode, self.main()), (0, self.head(a)))


if __name__ == "__main__":
    unittest.main()
