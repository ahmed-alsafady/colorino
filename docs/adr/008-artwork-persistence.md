# ADR 008: Artwork as atomic JSON files, reconciled on open

- Status: Accepted
- Date: 2026-12-16
- Deciders: Ahmed Nasr

## Context

Artwork must survive force-quits and crashes, be readable by both platforms, and survive illustration updates that rename or remove regions.

## Decision

- One JSON document per artwork, schema v1 ([spec](../../spec/artwork-format-v1.md)), written atomically with the previous file kept as `artwork.prev.json`.
- Unknown fields are preserved on read and write. A newer `schema_version` is never opened or overwritten.
- On open, artwork is reconciled with the installed illustration: data for missing regions moves to `orphaned` and comes back if the region returns. Nothing is deleted.
- The JSON files are the source of truth. Phase 2 adds a rebuildable index (SwiftData, Room).

## Consequences

- Both apps read each other's files; shared fixtures prove it.
- Listing many artworks needs the Phase 2 index for speed.
- Shape changes without a viewBox change are not detected automatically; content rules forbid moving a region's shape without retiring its id.
