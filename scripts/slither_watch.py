import time
import subprocess
from watchdog.observers import Observer
from watchdog.events import FileSystemEventHandler
from termcolor import colored
import os

class SlitherHandler(FileSystemEventHandler):
    def on_modified(self, event):
        if event.src_path.endswith(".sol"):
            print(colored(f"[SCAN] Change detected in {event.src_path}", "yellow"))
            result = subprocess.run(
                ["slither", "."],
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True
            )
            with open("slither.log", "w") as log_file:
                log_file.write(result.stdout)

            issues_found = "✓ No vulnerabilities found" if "No vulnerabilities" in result.stdout else "⚠ Vulnerabilities detected"
            print(colored(f"[RESULT] {issues_found}", "green" if "No vulnerabilities" in result.stdout else "red"))

if __name__ == "__main__":
    path = "contracts"
    event_handler = SlitherHandler()
    observer = Observer()
    observer.schedule(event_handler, path=path, recursive=True)
    observer.start()
    print(colored(f"🚀 Watching {path} for Solidity file changes...", "cyan"))
    try:
        while True:
            time.sleep(1)
    except KeyboardInterrupt:
        observer.stop()
    observer.join()
