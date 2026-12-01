# Game log input delta

## MODIFIED Requirements

### Requirement: Backend log notification lines become raid-exit events
Targrid SHALL turn a backend binary notification reporting `payloadType=userMatchOver` into a raid-exit event. Other binary payload types SHALL produce no event. A backend task waiting for application evidence SHALL NOT delay a raid exit.

#### Scenario: Raid exit
- **WHEN** the backend log holds `WebSocketSharp - binary message received: type=Notification, trackingId=<id>, payloadType=userMatchOver, payloadLength=393`
- **THEN** one raid-exit event is produced with that record's time

#### Scenario: Other notification
- **WHEN** the backend log holds a received-notification line with `payloadType=groupMatchRaidReady`
- **THEN** no event is produced

#### Scenario: Raid exit while a backend task waits
- **WHEN** the application snapshot ends in a partial line and the backend snapshot contains a complete task notification and a `userMatchOver` notification
- **THEN** the raid exit is published in that read and the task is not published until a complete application snapshot is read

### Requirement: Older session folders can be read once on request
On request, Targrid SHALL list session folders in folder-date order and read a chosen folder's application, backend and push-notifications logs once, from start to end, read-only. It SHALL use the same framing, limits, parsers and event order as the live reader, so each record keeps the same identity and time. A one-shot read SHALL NOT change the live reader's folder, status or "Raid logs:" line.

#### Scenario: Same identities as a live read
- **WHEN** a folder that was read live is later read once on request
- **THEN** each task and session-mode record has the same record identity and time as in the live read

#### Scenario: Folder-date order
- **WHEN** the log root holds `log_2026.11.02_10-00-00_1.3.0.0.48484`, `log_2026.10.30_20-27-43_1.3.0.0.48484` and a directory named `screenshots`
- **THEN** the listing names the two session folders, 2026-10-30 first, and leaves out `screenshots`

#### Scenario: One-digit hour
- **WHEN** the log root holds `log_2026.11.02_10-00-00_1.3.0.0.48484` and `log_2026.11.02_9-00-00_1.3.0.0.48484`
- **THEN** the listing names the 9:00 folder before the 10:00 folder, ordered by folder date and time, then by name

#### Scenario: Folder without an application log
- **WHEN** a requested folder has a backend or push-notifications log and no application log
- **THEN** its task observations are counted as skipped for no mode and no attributed task event is returned

#### Scenario: Folder cannot be opened
- **WHEN** a requested folder's selected files cannot be opened for reading
- **THEN** the read reports that folder unreadable, produces no event from it, and the live reader's status is unchanged

#### Scenario: Malformed record in an older folder
- **WHEN** an older folder's push-notifications log holds one record whose body is not valid JSON among valid task messages
- **THEN** the valid task events are produced and that record is counted as rejected for the read

### Requirement: Task attribution uses a complete application snapshot
Both readers SHALL snapshot backend and push-notifications before application. They SHALL consume the application snapshot in full, with no pending line, before releasing tasks from either log. A failed, short or partial application read SHALL defer live tasks or make a one-shot read unreadable without partial tasks. A missing application file retains the specified no-mode behavior.

#### Scenario: Live task arrives between file snapshots
- **WHEN** PvP is previously known and the game appends PvE followed by a task while the live reader takes its file snapshots
- **THEN** the task is published only after the corresponding application evidence is consumed, carries PvE, and matches a later one-shot replay

#### Scenario: Active-folder one-shot snapshot
- **WHEN** the application mode and its task are appended while a one-shot read snapshots an actively growing folder
- **THEN** any task included by the backend or push-notifications snapshot is attributed using the later application snapshot, matching a subsequent replay

#### Scenario: Application snapshot cannot be consumed
- **WHEN** the application read fails, ends before its snapshotted size or retains a partial line
- **THEN** live task delivery waits for a complete application read, and a one-shot read returns unreadable without partial task output

## ADDED Requirements

### Requirement: Backend task notifications become task events
Targrid SHALL read a backend `WebSocketSharp - message received: NOTIFICATION <id> new_message` line with one JSON message body. Numeric message types 10, 11 and 12 produce started, failed and finished events. The task ID is the first word of `templateId`; the shared message ID comes from the body. The text, sender and outer notification ID SHALL NOT determine the task or its state. Other message types SHALL produce no event.

#### Scenario: Backend finish text disagrees with type
- **WHEN** the backend writes `2026-09-03 21:29:45.493|1.1.0.1.46911|Info|backend|WebSocketSharp - message received: NOTIFICATION aaaaaaaaaaaaaaaaaaaaaaaa new_message [{"message":{"_id":"bbbbbbbbbbbbbbbbbbbbbbbb","type":12,"templateId":"cccccccccccccccccccccccc successMessageText","text":"quest started"}}]` as one complete line
- **THEN** a task-finished event is produced for that task ID at the backend header time

#### Scenario: Malformed or unattributable backend task body
- **WHEN** a backend `new_message` contains invalid JSON or a task message without a usable task or message ID
- **THEN** the record is rejected visibly, produces no event, and later valid records are still read

#### Scenario: Backend notification of another type
- **WHEN** the backend log has a valid `new_message` of type 4 or 15
- **THEN** it produces neither a task event nor a flea-sale event
