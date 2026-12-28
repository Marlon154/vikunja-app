"""Checks the fork's workflow .github/workflows/fork-apk.yaml beyond what
test_github_workflows.py checks of every workflow (docs/fork/README.md)."""
import json
import os
import re
import subprocess
import unittest

from test_github_workflows import ROOT, WORKFLOWS, load, runs, steps, triggers

SCRIPT = os.path.join(ROOT, 'tool', 'ci', 'fork_apk.sh')
SECRETS = {name: f'${{{{ secrets.{name} }}}}' for name in ('FORK_KEYSTORE_BASE64', 'FORK_KEY_PROPERTIES')}


class ForkApkTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.workflow = load(os.path.join(WORKFLOWS, 'fork-apk.yaml'))
        cls.jobs = cls.workflow['jobs']

    def test_prod_builds_and_no_tag_does(self):
        on = triggers(self.workflow)
        self.assertEqual(set(on), {'push', 'workflow_dispatch'})
        self.assertEqual(on['push'], {'branches': ['prod']})

    def test_signing_waits_for_the_tests(self):
        self.assertEqual(self.jobs['ci']['uses'], './.github/workflows/ci.yaml')
        self.assertEqual(set(self.jobs['sign']['needs']), {'ci', 'build'})
        self.assertNotIn('if', self.jobs['sign'])

    def test_the_key_meets_no_build_code(self):
        self.assertEqual(list(runs(self.jobs['build'])), ['tool/ci/fork_apk.sh build'])
        self.assertEqual(list(runs(self.jobs['sign'])), ['tool/ci/fork_apk.sh sign'])
        for name, job in self.jobs.items():
            for step in steps(job):
                with self.subTest(name, step=step.get('run') or step.get('uses')):
                    if step.get('run') == 'tool/ci/fork_apk.sh sign':
                        self.assertEqual(step['env'], SECRETS)
                    else:
                        self.assertNotIn('secrets.', json.dumps(step))
        with open(SCRIPT, encoding='utf-8') as f:
            sign = re.search(r'^sign\(\) \{\n(.*?)^\}$', f.read(), re.DOTALL | re.MULTILINE)[1]
        self.assertNotRegex(sign, r'\b(?:flutter|dart|gradlew?|setup_flutter|ci_gradle_setup)\b')

    def test_signing_without_the_key_says_what_is_missing(self):
        env = {key: value for key, value in os.environ.items() if key not in SECRETS}
        result = subprocess.run([SCRIPT, 'sign'], env=env, capture_output=True, text=True)
        self.assertEqual(result.returncode, 1)
        self.assertIn('FORK_KEYSTORE_BASE64 and FORK_KEY_PROPERTIES are not both set', result.stderr)


if __name__ == '__main__':
    unittest.main()
