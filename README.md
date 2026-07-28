# AUTOSAR R25-11 Mirror — Rogers_NAS

Complete AUTOSAR **R25-11** specification mirror (Classic + Adaptive + Foundation),
organized into AUTOSAR's own **architecture taxonomy** (the cluster grouping shown on
autosar.org's standards pages). **327 PDFs.** Downloaded for GM Ethernet Systems
Architect interview prep (JR-202612955).

## Layout

```
R25-11/
├── CP/   Classic Platform   — layered BSW stack, top→hardware
│   ├── 01 Application Interfaces        08 Off-board Communication Services   16 Memory Drivers
│   ├── 02 Runtime Environment           09 IO Hardware Abstraction            17 Crypto Drivers
│   ├── 03 System Services (Global Time) 10 Onboard Device Abstraction         19 IO Drivers
│   ├── 04 Diagnostic Services           11 Memory Hardware Abstraction        20 Libraries
│   ├── 05 Crypto Services               12 Crypto Hardware Abstraction        21 Methodology and Templates
│   ├── 06 Memory Services               13 Communication Hardware Abstraction 22 Safety and Security
│   ├── 07 Communication Services        14 Microcontroller Drivers            23 General and Types
│   └── ...                              15 Communication Drivers              24 Release Documentation
├── AP/   Adaptive Platform  — Introduction, Application APIs, Runtime and Core,
│         Communication, Storage, Security and IAM, Diagnostics, Configuration, ...
└── FO/   Foundation         — Objectives, Software Architecture, Protocols (SOME/IP,
          TSN, time sync), Safety and Health, Security, Methodology, General
```

Folders are numbered in architecture-stack order. **Filenames keep their document type**
(`AUTOSAR_<CP|AP|FO>_<SWS|PRS|RS|EXP|TPS|TR|...>_<Name>.pdf`), so the doc category is never
lost. Numbering gaps (e.g. CP has no `18`) mean that cluster had zero docs this release.

## Interview focus
See **[ETHERNET-SHORTLIST.md](ETHERNET-SHORTLIST.md)** — the ~20 docs that map to this role,
with each mapped to a JD requirement and its folder location, plus TSN / Open-Alliance-TC
talking points and a stack diagram.

## Scripts (all re-runnable; HTTP via `curl` — python.org SSL can't verify autosar.org)
| Script | Purpose |
|---|---|
| `organize-by-architecture.py` | Rebuild this taxonomy from AUTOSAR's Solr `architectureElement` facets; also fetches any doc the index lists but the mirror lacks. |
| `fetch-full-mirror.sh` | Enumerate + download every doc from the ReleaseOverview PDFs into a flat `PLAT/CAT/` tree. |
| `fetch-ethernet-docs.sh` | Download just the Ethernet shortlist. |
| `organize-release-zips.sh` | Sort a manually-downloaded release-ZIP dump into the tree. |

## Refresh for a future release
```bash
AUTOSAR_RELEASE=R26-11 ./fetch-full-mirror.sh .
AUTOSAR_RELEASE=R26-11 python3 organize-by-architecture.py .
```
(Update the `GROUPS` facet lists in the Python if AUTOSAR renames clusters.)

Source: <https://www.autosar.org/standards> · no login required for public releases.
