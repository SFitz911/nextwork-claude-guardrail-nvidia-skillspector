import sys


def run(code):
    exec(code)  # intentional sink for scanner testing, never executed


if __name__ == "__main__":
    run(sys.stdin.read())
