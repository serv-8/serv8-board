# Serv8:Board - Operations Board App

**Website: [serv.sentin8.dev](https://serv.sentin8.dev/)** - the product pages, the design of record per service, and the security model.

## Summary

Serv8:Board is the operations board for the serv8 vertical: the SLA breach
watch, availability and continuity targets with RTO/RPO, capacity forecasts with
accept/dismiss decisions, and disaster-recovery test results, on one screen. It
reads `serv8-ops` through the Sentin8:BFF proxy and recomputes nothing.

## Motivation

Availability, capacity and SLA breach are asked together - "is the service about
to miss its promise, and do we have the headroom to prevent it?" - so splitting
them across tabs makes an operator click through the answer to one question. And
because the vertical's SLM design rests on there being exactly one implementation
of the deadline and breach math, the board must display the service's numbers,
never derive its own.

## Architecture & High-Level Design

```mermaid
graph TD
    subgraph app["Serv8:Board (Flutter web)"]
        SHELL["BoardShell"]
        BOARD["BoardPage<br/>breach · availability · capacity · DR"]
        CLIENT["BoardClient"]
    end
    BFF["Sentin8:BFF"]
    OPS["serv8-ops"]
    SHELL --> BOARD --> CLIENT --> BFF --> OPS
```

## Key Traits and Data Structures

- `BoardClient` - availability targets (get/put), breach risk, capacity
  forecasts (list/decide), DR tests (list/result), report (get).
- Models: `AvailabilityTarget`, `BreachRisk`, `CapacityForecast`, `DrTest`
  (with `passed`), `ServiceReport`.
- `BoardContext` / `BoardScope` - runtime, auth, typed client.

## Rationale, Trade-offs, and Alternatives

**Why one board.** The questions are asked together; tabs would separate them.

**Why the client computes nothing.** A breach probability recomputed client-side
is a second answer to one question. The board shows `probability` as returned.

**Why the only writes are recorded facts.** Accepting a forecast and recording a
DR result are facts about what happened, not derived numbers, so they cannot
drift from the service's math the way a client-computed value would.

## Security & Compliance

- Operations scopes only; no token held client-side.
- Bootstrap fails closed.
- Every figure is a service-stored fact; no client-side arithmetic on promises.

## Run it

```bash
make start   # backend deps up, then the Flutter web dev server on :3200
make test    # widget + client tests
make build   # the web bundle
```
