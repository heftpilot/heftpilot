# Trying out a draft (parents' area)

A moderator practises a draft in the app before approving it in the
account. Button "In dieser App ausprobieren" on the draft page (only shown
in the app's web view) opens `heftpilot://probe?basis=<url>&entwurf=<id>&klasse=<kennung>`.

- The web view hands the link to the app (`KontoZiel.probe`, `probeAusLink`
  in `lib/utilities/probe.dart`); it is taken only for https, the draft API
  path and a draft id. The credentials go only to the server the app is
  connected to.
- `Probe.laden` fetches `katalog.json` and the package with the app's own
  access and puts the lists in under the package `probe-<entwurf>.<paket>`
  with the real class key, so learning progress hangs on the same card keys
  as the later entry.
- `Ablage.listen()` leaves such lists out: the children never see them and
  they count in no statistic, plan, stamp or round. `Ablage.probeListen()`
  returns them for the area "Entwürfe ausprobieren" (`ProbeSeite`, behind
  the PIN).
- `Probe.aufraeumen` asks `…/entwuerfe/stand?ids=` : approved, rejected or
  deleted drafts go (an approved one arrives as the real entry), a changed
  one is loaded again, a server that cannot be reached changes nothing.
- Videos on the server (`server:` media) are not loaded for a draft.
