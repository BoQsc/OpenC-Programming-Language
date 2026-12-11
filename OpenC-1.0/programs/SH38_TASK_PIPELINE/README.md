# SH-38 live task pipeline

Public safe APIs only. Build `openc build --project=programs/SH38_TASK_PIPELINE/openc.project.json --output=task-pipeline.exe`.

```text
task-pipeline PRODUCER [ARG ...] -- CONSUMER [ARG ...]
```

Each side names a real executable with at most 64 structured arguments. No shell is invoked; metacharacters have no shell meaning. The separator is the first standalone `--` after the producer executable. Both children inherit the caller's working directory and environment. The producer receives EOF on stdin. The consumer receives producer stdout incrementally, before producer exit. Consumer stdout is forwarded live; producer and consumer stderr are forwarded independently to the parent's stderr.

One 16 KiB pending producer chunk and one 16 KiB forwarding buffer are retained, never whole output. A busy consumer stops producer reads while both stderr streams and consumer stdout continue draining. OS pipes provide bounded backpressure. Each child has a 30-second lifetime, independent 16 MiB stdout/stderr totals, and a 64 MiB job-memory limit. The limit covers descendants, which are terminated when their root exits or the owner closes. End-of-input waits for the accepted pending stdin write before sending EOF.

Exit: consumer nonzero exit first, otherwise producer exit; usage 2, operational/forwarding failure 3, timeout 4, output limit 5. All error paths close both task owners. Redirected streams are binary-preserving; console fallback requires complete UTF-8 chunks and reports an error for an incomplete/invalid UTF-8 chunk rather than replacing bytes silently.

The maintained verifier proves prompt-before-input, separate streams, backpressure, consumer output while producer remains alive, launch failure, exit status, timeout, cancellation, output/memory bounds and repeated cleanup in both native and CLI-script modes. This source is not an embedded-runtime qualification claim until that verifier passes on the final SH-38 binary.
