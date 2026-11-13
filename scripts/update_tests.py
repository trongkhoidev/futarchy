import os
import re

TESTS_DIR = "tests"

# The pattern looks for autocrat::submit_proposal(
# then some args until the second string::utf8(...)
pattern = re.compile(
    r'(autocrat::submit_proposal\s*\([^,]+,\s*string::utf8\([^)]+\)\s*,\s*string::utf8\([^)]+\)\s*,)',
    re.DOTALL
)

def process_file(filepath):
    with open(filepath, 'r') as f:
        content = f.read()

    new_content = pattern.sub(r'\1 b"TICK", b"CAT",', content)

    if new_content != content:
        with open(filepath, 'w') as f:
            f.write(new_content)
        print(f"Updated {filepath}")

for root, _, files in os.walk(TESTS_DIR):
    for filename in files:
        if filename.endswith(".move"):
            process_file(os.path.join(root, filename))
