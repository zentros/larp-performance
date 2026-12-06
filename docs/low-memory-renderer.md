# Low-memory renderer architecture

Target a discrete D3D12 GPU with 4 GiB of local memory and a host with 16 GiB RAM. Preserve console-visible memory semantics and the lighting, terrain, and UI of the original renderer. Treat 60 native FPS as motivation. Establish the real-frame budget independently of frame generation.

## Memory ownership is the migration boundary

The current regions table tracks GPU-owned and taken ranges. shadow::loose rounds a request outside a known buffer to a 4 MiB grid. In the partial-overlap case it logs window_over_taken and can still mirror guest bytes. That path can expose out-of-date bytes. The warning does not establish that it caused the observed lighting artifacts.

Extend the existing range index to partition a request at changes of backing allocation, ownership, and mapping generation. Track the latest writer and its queue fence per affected range. A descriptor lookup returns an existing resource and offset when a single compatible allocation covers it. For a mixed range requiring one contiguous binding, assemble a GPU-side view buffer from the authoritative pieces. Copy CPU-dirty regions from upload storage and GPU-dirty regions from their producing resources after the necessary queue dependency. Preserve alignment, strides, UAV semantics, and alias barriers. A writable assembled binding needs explicit writeback to its owners. Keep unsupported writable cases on the reference implementation until alias and writeback semantics are covered.

Invalidate derived bindings on CPU write, remap, release, and alias reuse. Retire old resources and descriptors only after all consuming queue fences complete. Never use a frame count or an address alone as proof that a resource can be recycled.

## Residency and streaming

Keep render targets, active geometry and working textures local where supported. Estimate peak demand including transient resources, driver allocations and in-flight uploads. Use the process-local DXGI budget and system commit headroom. Reuse existing cardmem, pager and heap accounting. Count physical backing once across aliases. Bound staging, decompression and prefetch by bytes as well as job count. Apply backpressure to speculative jobs first. Avoid moving live allocations back and forth during a single streaming burst.

## Submission and presentation

Record resource accesses alongside translated command lists. Start by using that information to omit provably redundant transfers and to place cross-queue waits at the first dependent use. Preserve guest queue order, fence visibility, and barriers. Offload independent decode and upload preparation to bounded workers. Keep input and present off the compilation path wherever valid cached pipelines exist. Async compute is an option only for work with independent inputs and outputs.

FSR 2x remains downstream of real rendering. Track real-frame cadence, generated-frame spacing, and queue depth independently. A present counter cannot certify controller responsiveness.

## Landing sequence

1. Introduce range resolution in observation mode beside the existing resolver. Exercise remap, partial overlap, overlapping writes, multi-queue readers, and in-flight release with synthetic workloads.
2. Migrate read-only buffer descriptors first. Compare bytes at consumers using deterministic fixtures. Count copied bytes, fallback reasons, and local/shared residency.
3. Migrate writable aliases and GPU-to-CPU reads after fence and writeback tests pass. Remove duplicate backing incrementally as consumers migrate.
4. Connect the residency budget and submission scheduler to the same lifetime records. Retire old paths only after parity.
5. Use one reusable representative capture and a sustained traversal for promotion. Check image correctness, stalls, frame time and memory growth. Request player input for the final feel and visual check. Keep the known-good runtime available throughout migration.


## Demand-driven graphics pipeline creation

For experiments, set `LARP_DEMAND_GRAPHICS=1` before launch. In this mode the renderer interns graphics pipeline descriptions at creation and queues previously used graphics pipelines on workers when the title creates them. It materializes unfamiliar pipelines when a draw first requests them. Compute pipelines still enter the worker queue at creation. A first use waits for the required pipeline and can stall on a cold driver cache. This avoids holding menu input while workers process the full list of pipelines from previous runs. The ordinary launcher retains its existing warm-up behavior.
