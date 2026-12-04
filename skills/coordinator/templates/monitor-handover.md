# Hand-over <lane> (written <MM-DDTHH:MMZ> / <HH:MM> report time zone)

Lane: <what it watches: app, account, log group, distribution>. Read common.md and brief-<lane>.md first.
Last window: <query window>, run at <HH:MMZ>. Cursor: <last timestamp or "rolling window">.
Last tick: <one line of numbers: requests, 5xx %, errors by class>.

## Tick recipe (tested)
- <query or command, exactly as it ran, in check order>

## Signals already written (signals/<lane>.md; do not repeat)
- <n> <signature> (<state: fixed, quiet since …, open>)

## Ruled non-error (do not signal; count only)
- <signature or URL pattern> (<who ruled: user or coordinator>, <when>)

## Open watch items
- <what to check next, and why>

<lane> writes no run record, no repo and no production setting. <n> counts the rotations of this lane from 1.
ROTATE <lane> <n>
