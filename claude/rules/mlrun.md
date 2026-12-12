On this machine (WSL with 9 GB of RAM, about 7.5 usable, and one 6 GB
GPU), run anything that loads a model or large arrays under `mlrun`
(`~/.local/bin/mlrun`, from the devtools repo; its header says why), for
example `mlrun --high 4G --max 5G --gpu python script.py`. Run
`mlrun --status` before and `mlrun --last` after.

- `--gpu` for anything that touches CUDA: its VRAM check refuses to start
  on a busy card, where a framework would fall back to the CPU and balloon.
  Pass `device="cuda"`, never `"auto"`, and fail if CUDA is missing.
- Keep the footprint down: load in fp16 or bf16 with
  `low_cpu_mem_usage=True`; keep host copies of activations in fp16, and
  reduce them or write them to disk per layer or batch rather than holding
  every layer and prompt at once.
- Memory-map large data that is written once and then only read: load
  weights from safetensors (memory-mapped by default), and open saved
  arrays with `np.load(path, mmap_mode="r")`. This costs nothing while RAM
  is free (cached pages read at RAM speed), and under pressure the kernel
  drops those pages and re-reads them from disk instead of swapping or
  killing the job. Don't apply it to arrays still being written or to hot
  inner-loop buffers; there it only adds disk I/O.
- A kill at MemoryMax (exit 137) is the intended outcome: shrink the job.
  Do not raise the cap past about 6G, and never bypass mlrun.

**Why:** outside mlrun a job runs in WSL's own cgroup (`/init.scope`),
where an overshoot is a global OOM that takes WSL down with every shell,
tmux and kitty window. On 2026-12-11 a probe evaluation holding eight
models' fp32 activations (7.5 GB) did exactly that.
