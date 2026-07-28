# AUTOSAR Ethernet Shortlist — GM Ethernet Systems Architect (JR-202612955)

The ~20 docs (of 327 in the full mirror) that actually map to this role. Release: **R25-11**.
Source pattern: `https://www.autosar.org/fileadmin/standards/R25-11/<CP|AP|FO>/AUTOSAR_<...>.pdf`

> There is **no official AUTOSAR GitHub**. Specs + ARXML schema come only from the
> autosar.org release ZIPs. Useful OSS to see it run: `COVESA/vsomeip` (SOME/IP),
> `langroodi/Adaptive-AUTOSAR` (ara::com sim), `Iandiehard/diag-client-lib` (DoIP).

## Where the Ethernet docs live (AUTOSAR architecture taxonomy on the NAS)

The mirror is organized by AUTOSAR's own `architectureElement` clusters. Your Ethernet
shortlist is spread across these folders — study them in this order:

| Folder | Ethernet-relevant docs |
|---|---|
| `CP/07 Communication Services/` | TcpIp, SocketAdaptor (SoAd), EthernetStateManager, UDPNetworkManagement, SOMEIPTransformer |
| `CP/13 Communication Hardware Abstraction/` | EthernetInterface (EthIf), **EthernetSwitchDriver (EthSwt)**, EthernetTransceiverDriver (EthTrcv) |
| `CP/15 Communication Drivers/` | **EthernetDriver (Eth)** |
| `CP/03 System Services/` | TimeSyncOverEthernet (EthTSyn), SynchronizedTimeBaseManager (StbM) — "Global Time" |
| `CP/04 Diagnostic Services/` | DiagnosticOverIP (DoIP) |
| `FO/03 Protocols/` | SOMEIP + SOMEIP-SD (+RS), **TimeSyncOverEthernetProtocol** (gPTP/802.1AS) |
| `AP/04 Communication/` | CommunicationManagement (`ara::com`), TimeSynchronization |

## Classic Platform (CP) — the lower/middle stack you'll be grilled on

| Module | Doc (base name) | Why it matters for the JD |
|---|---|---|
| **Eth** (driver) | `CP_SWS_EthernetDriver` | Controller/MAC driver — data-link layer internals ("switch internals & comm SW stack"). |
| **EthIf** | `CP_SWS_EthernetInterface` | Abstraction over Eth/EthSwt/EthTrcv; frame RX/TX, PHY mgmt hooks. |
| **EthSwt** | `CP_SWS_EthernetSwitchDriver` | **Switch driver internals** — VLAN, port config, mirroring, mgmt. JD calls out "advanced knowledge of Ethernet switch behavior." |
| **EthTrcv** | `CP_SWS_EthernetTransceiverDriver` | PHY/transceiver control — ties to 10BASE-T1S / 100/1000BASE-T1, TC10 wake/sleep. |
| **EthSM** | `CP_SWS_EthernetStateManager` | Network state (comm/no-comm) — links to ComM. |
| **TcpIp** | `CP_SWS_TcpIp` | The TCP/IP/UDP/ARP/ICMP/DHCP stack. JD: "networking stacks like TCP/IP." |
| **SoAd** | `CP_SWS_SocketAdaptor` | Socket adaptor — maps PDUs to sockets; the glue under SOME/IP & DoIP. |
| **UdpNm** | `CP_SWS_UDPNetworkManagement` | Ethernet network management (partial networking). |
| **DoIP** | `CP_SWS_DiagnosticOverIP` | Diagnostics over IP — relevant to triage/debug responsibilities. |
| **SomeIpXf** | `CP_SWS_SOMEIPTransformer` | SOME/IP serialization transformer (COM stack). |
| **EthTSyn** | `CP_SWS_TimeSyncOverEthernet` | **gPTP / 802.1AS** time sync over Ethernet — core TSN. |
| **StbM** | `CP_SWS_SynchronizedTimeBaseManager` | Synchronized time base manager — feeds EthTSyn. |
| — | `CP_TR_ReleaseOverview` | Index of every CP doc in the release. |

## Foundation (FO) — cross-platform protocol specs (don't skip)

| Doc | Why |
|---|---|
| `FO_PRS_SOMEIPProtocol` | The SOME/IP wire protocol — message format, RPC, TP. JD names SOME/IP explicitly. |
| `FO_PRS_SOMEIPServiceDiscoveryProtocol` | SOME/IP-SD — offer/find, eventgroups, subscribe. |
| `FO_PRS_TimeSyncOverEthernetProtocol` | The gPTP/802.1AS **wire protocol** for time sync over Ethernet (renamed/split per-medium in R25-11) — pairs with EthTSyn. |
| `FO_RS_TimeSync` | Requirements on time synchronization — the "why" behind the protocol. |
| `FO_EXP_SWArchitecturalDecisions` | CP vs AP architecture rationale — great big-picture framing. |
| `FO_TR_ReleaseOverview` | Index of FO docs. |

> **R25-11 changes worth knowing (good interview signal):** LdCom was merged into **COM**
> (as "LargeDataPath"); the generic time-sync PRS was split into per-medium specs
> (`TimeSyncOverEthernetProtocol`, `TimeSyncOverCANProtocol`); CP added **DDS** support and
> a **Vehicle Data Protocol**; Rust appears in the CP outlook and AP codebase.

## Adaptive Platform (AP) — the SDV / next-gen angle

| Doc | Why |
|---|---|
| `AP_SWS_CommunicationManagement` | **`ara::com`** — the AP comms API, SOME/IP & DDS bindings. JD: "next-gen SDV architectures." |
| `AP_SWS_TimeSynchronization` | AP time sync API — redundancy/sync strategy talking points. |
| `AP_TR_ReleaseOverview` | Index of AP docs. |

## How the pieces stack (talking-point cheat)

```
Application / ara::com (AP)  |  RTE + SWCs (CP)
        SOME/IP (+ SD)  <-- serialization: SomeIpXf
              SoAd  (socket adaptor)
           TcpIp  (TCP/UDP/IP/ARP/ICMP/DHCP)
   EthTSyn/StbM (gPTP 802.1AS)   UdpNm (NM)
              EthIf  (interface abstraction)
     Eth (MAC) | EthSwt (switch) | EthTrcv (PHY)
   PHY: 10BASE-T1S (multidrop) / 100/1000BASE-T1  + TC10 sleep/wake
```

**TSN threads to rehearse** (JD explicitly requires TSN): 802.1AS (time sync, EthTSyn),
802.1Qbv (time-aware shaper / TAS), 802.1Qav (credit-based shaper), 802.1Qbu+802.3br
(frame preemption), 802.1CB (FRER redundancy), 802.1Qci (per-stream policing). Map each
to the JD line items: "traffic prioritization/shaping," "redundancy strategies,"
"latency reduction," and "Differentiated Services in 10BASE-T1S."

**Open Alliance TCs to name-drop:** TC10 (sleep/wake), TC14 (channel/EMC test), TC18 (RCP —
Remote Configuration Protocol; the JD calls out RCP use cases), plus TC on 10BASE-T1S.
