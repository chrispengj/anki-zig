# ANKIZ

Can be built as a library or a CLI that downloads/syncs with anki

Calls the endpoints:

`https://sync.ankiweb.net/sync/hostKey`
`https://sync.ankiweb.net/sync/meta`
`https://sync30.ankiweb.net/sync/download`
`https://sync30.ankiweb.net/sync/upload`

Needs to:
Compress body with zstd, and decompress body from hostKey and downlaod
Create a session key, use it for all requests
Login first with hostKey
Get server location from meta endpoint, use that in all requests after
Call download, decompress output, use as sqlite file
Call upload with compressed sqlite file

