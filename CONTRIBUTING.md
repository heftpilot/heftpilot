# Contributing to Heftpilot

Thanks for your interest! Heftpilot is a small private project: a learning
app that lets children practise what is written in their own school exercise
book. Issues and pull requests are welcome.

## How to contribute

- **Issues:** describe what happened, what you expected, the app version
  (Settings → „Über Heftpilot“) and the device. German or English is fine.
- **Pull requests** go against `main`. Keep them small and focused; for larger
  changes please open an issue first so we can agree on the approach.
- Commit messages in English, one line summary plus a short body if needed.
- Before opening a PR:

  ```
  flutter analyze
  flutter test
  ```

  Both must pass. New behaviour comes with a test.
- The app's user interface is German (children and parents in Germany);
  code identifiers follow the existing (mostly German) naming.

## Data protection

- **No real data of children, parents, teachers or schools** in code, tests,
  screenshots or issues: no names, no school names or codes, no photos of
  real exercise books. Use invented examples.
- Do not add tracking, analytics or advertising SDKs.

## License

Heftpilot is licensed under the [Apache License 2.0](LICENSE). By
submitting a contribution you agree that it is licensed under the same terms
(section 5 of the license).

## How changes reach the app

Development happens in a private repository; this public repository receives
one commit per store release. Merged pull requests are carried over into the
private repository and appear in the next release.
