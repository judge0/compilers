# Judge0 Compilers

This repository builds Linux amd64 compiler images for [Judge0](https://github.com/judge0/judge0). A standalone image installs one language. The combined CE image installs all active languages. Both include [Isolate](https://github.com/ioi/isolate) and the complete [language catalog](languages.json).

## Quick start: build and test one entry

Docker is the only engine required to build images and test changes. Podman support is paused. From the repository root, build entry `213`, C with Clang 9.0.1. Use a Linux amd64 host with a local rootful Docker daemon. The build downloads packages. The execution test runs offline.

```sh
docker build --platform linux/amd64 --build-arg LANGUAGE=213 -t localhost/judge0-clang:9.0.1 .
docker run --rm --network=none localhost/judge0-clang:9.0.1 cat /usr/local/share/judge0/languages/languages.json
bin/run-tests docker 213
```

Find ID `213` in the catalog. Its source file is `main.c`. Its commands are `/usr/local/share/judge0/languages/213/compile` and `/usr/local/share/judge0/languages/213/run`. The last command builds a disposable image and tests both commands inside Isolate.

## Language catalog

Every image includes an exact copy of [languages.json](languages.json) at `/usr/local/share/judge0/languages/languages.json`. The array lists all IDs in numeric order. Each row has six fields: `id`, `name`, `is_archived`, `source_file`, `compile_cmd`, and `run_cmd`. Missing values use JSON `null`.

An active language has a recipe in this repository. A standalone image lists every active language but installs only the selected one. Workers must skip archived rows first. For each active row, test whether `run_cmd` exists and is executable inside the image. If `compile_cmd` is non-null, run it before `run_cmd`. Archived commands are historical data. Never execute them.

The initial catalog uses Judge0 CE’s [active](https://github.com/judge0/judge0/blob/master/db/languages/active.rb) and [archived](https://github.com/judge0/judge0/blob/master/db/languages/archived.rb) records and the additional recipes here. Maintain `languages.json` in this repository. When adding a recipe, add its active row in the same change. The build compares all active rows with the recipes, even for standalone images. When retiring a recipe, remove its registry entry and set `is_archived` to `true`. Keep the row’s ID and all other values. Never assign that ID to another language.

## Task guide for contributors and agents

| If you need to… | Start here | How to verify it |
| --- | --- | --- |
| Change a compile or run command | Edit `config.toml` in the entry’s [language directory](languages). [default.nix](default.nix) turns it into a script. | Rebuild that ID, read its image catalog, and run its standalone test on Docker. |
| Pin or replace a toolchain | Find the entry’s `toolchain` key. Follow it through [nix/toolchains.nix](nix/toolchains.nix) to [nix/pins.json](nix/pins.json) or [nix/custom.nix](nix/custom.nix). | Check the selected compiler or interpreter version, then test each ID that uses the changed key. A greeting alone does not establish a version. |
| Add a file needed at runtime | Use [nix/resources.nix](nix/resources.nix). See the JUnit JAR for `205` or the local NUnit packages for `223`. | Add a fixture that actually uses the file and run the standalone test with the network disabled. |
| Change a submission fixture | Edit the file named by `source_file` beside `config.toml`, or the files under `fixture/` for a multi-file entry. Output assertions live in [tests/run-entry](tests/run-entry). | Run that entry. Check the specialized behavior as well as stdout. |
| Change image build or cleanup behavior | Read the [Dockerfile](Dockerfile), [bin/run-tests](bin/run-tests), and [tests/test-runner-cleanup](tests/test-runner-cleanup). | Run the Docker cleanup suite. For image build changes, also build and test a real standalone entry. |

## From recipe to execution: C with Clang 9.0.1

1. **Select the recipe.** The [Clang recipe](languages/c-clang-9.0.1/config.toml) records the public ID, name, and source filename. Entry `213` expects `main.c`. Its compile recipe is `clang main.c -o main`; its run recipe is `./main`. Builds use the checked-in definitions and do not query the Judge0 APIs.
2. **Resolve the toolchain.** [nix/toolchains.nix](nix/toolchains.nix) selects tools for the entry. Entry `213` uses toolchain key `10013` in [nix/pins.json](nix/pins.json). That key selects the Nixpkgs revision, package attribute `clang_9`, and expected version `9.0.1`. [default.nix](default.nix) checks the package version for this pin. Other entries can use custom packages or add tools such as a linker to their command path.
3. Generate the commands. Nix writes a compile script and a run script. Each sets `PATH` for this entry before executing its recipe. Nix links the scripts into the entry’s directory under the names `compile` and `run`.
4. Assemble the image. [bin/install-languages](bin/install-languages) builds the entry and asks Nix for its *closure*: the store paths the result references, including dependencies. It copies those paths into `/image/nix/store`, links the entry’s directory, and copies the catalog. The Dockerfile copies `/image/` into the Ubuntu 26.04 runtime image. The final image uses the stored tools directly and needs no Nix daemon at runtime.
5. **Execute the entry.** Place `main.c` in the sandbox working directory. Invoke the catalog’s `compile_cmd` there. If compilation succeeds, invoke `run_cmd` in the same directory with the submission’s stdin. For this recipe, the `main` created by Clang is the executable that the run script starts. The test runner follows this path with the network disabled.

### Language directories and IDs

Each entry owns one directory in [languages](languages). Use the lowercase display name with hyphens between words and keep version dots. Write `cpp`, `csharp`, `fsharp`, and `dotnet` for C++, C#, F#, and .NET. The [public ID registry](languages/registry.toml) maps each ID to its recipe directory. The build rejects duplicate IDs and mismatches between the registry and recipes.

New entries use consecutive IDs starting at `300`. The first 29 use `300–328`, so the next ID is `329`. Use the same ID in the registry and `config.toml`. Never reuse an ID. The retired IDs `20000–20028` are not aliases.

CE IDs are unchanged. Former Extra CE entries use `200 + original ID`. IDs `216–219` are unused because [Extra CE archived entries 16–19](https://extra-ce.judge0.com/languages/all). Visual Basic and multi-file programs keep their CE IDs, `84` and `89`. The retired `10000 + original ID` values are not aliases.

Each config declares `id`, `name`, and `run`. Omit `compile` for entries without compilation, and omit `source_file` for multi-file submissions. Set the corresponding catalog fields to `null`. `toolchain` is an optional string key for shared Nix packaging. For example, [Java](languages/java-openjdk-14.0.1) and [JUnit](languages/java-test-openjdk-14.0.1-junit-platform-console-standalone-1.6.2) both select `"10004"`, but each directory contains its own test program.

For new entries, set `version_check` to a shell command that fails if the tool reports the wrong version. The image build runs it with the entry’s toolchain on `PATH`. For example, PyPy 8.1.1 on Linux x64 reports Python 3.12.15, so entry `321` uses that version in its name and test.

By default the runner tests three greetings. For a different assertion, add a `[test]` table and set `check` to `"fixed-output"`, `"junit"`, `"gtest"`, or `"nunit"`. This setting selects the assertion; it does not skip execution. The multi-file entry owns a `fixture/` directory, which the runner archives before each test. Test settings and fixture files are not part of the public JSON catalog.

MPI C (`206`) and MPI C++ (`207`) declare separate toolchain keys. Both use the [same Nix package](nix/custom.nix), which builds Open MPI 3.1.3 with GCC and G++ 8.4.0 against one glibc. During installation, the package checks the `mpiexec` version and the compiler versions reported by `mpicc` and `mpicxx`. Each submission compiles with its language’s wrapper and runs with two local MPI processes. MPI Python (`208`) keeps its previously pinned Open MPI package for `mpi4py`.

### How other entries differ

| Entry | Input | Worker behavior |
| --- | --- | --- |
| `71`, Python 3.8.1 | `script.py` | `compile_cmd` is null. Invoke `run_cmd` directly; its recipe runs `python3 script.py`. |
| `89`, multi-file program | `source_file` is null | Unpack the files into the working directory. The compile wrapper runs `compile` with Bash if the file exists. The run wrapper runs `run` with Bash. |
| `44`, Executable | `a.out` | Skip compilation. The run wrapper sets the executable bit and starts the supplied amd64 binary. |

An entry can also need data outside its source file. For example, `205` uses a JUnit JAR packaged at build time. Its command can refer to `$profile`, which the wrapper sets to `/usr/local/share/judge0/languages/<id>`. Each Python-for-ML recipe declares its own `python_packages` list, currently NumPy. Change that entry’s list rather than adding packages to all Python interpreters.

## Build the combined image

Omit `LANGUAGE`, or set it to `all`:

```sh
docker build --platform linux/amd64 -t judge0/compilers:ce .
```

The installer builds each selected entry separately. It copies a store path only once, even when several entries need it. Different toolchain versions can coexist because each entry’s scripts select their own tools.

Normal builds use a persistent `/nix` build cache. Tests select the `test-image` target instead. That target builds without the persistent mount and copies the runtime files into the same Ubuntu base. Both paths build Isolate from a pinned commit on upstream `master`. To update it, run `git ls-remote https://github.com/ioi/isolate.git refs/heads/master` and set `ISOLATE_REV` in the Dockerfile to the full commit ID. The build checks that the downloaded commit matches the pin.

## How the sandbox test runs

The engine, the account that starts Isolate, and the submission have different roles:

1. The engine starts a privileged test container as root, with a private cgroup namespace and no network. A cgroup is a Linux mechanism for accounting for and limiting processes. [bin/init-test-cgroup](bin/init-test-cgroup) enables the memory and CPU-set controllers and registers the cgroup path for Isolate.
2. The initialization script switches to `judge0`. The image configures this account with passwordless sudo. [tests/run-entry](tests/run-entry) checks the account name and starts Isolate from this account.
3. Isolate runs the submission as its unprivileged sandbox user. The test checks that the UID inside the box is `60000`. It exposes `/nix/store` read-only, copies the fixture into the box, and runs the generated commands there. It cleans up the box on exit.

The privileged setup above is the test harness. For worker deployment, see the [Isolate installation manual](https://www.ucw.cz/isolate/isolate.1.html#_installation) for cgroup delegation.

## Run and interpret the tests

Use a rootful engine on a Linux amd64 host with cgroup v2 and the `memory` and `cpuset` controllers. The host runner needs `setpriv` from util-linux and Python 3.11 or newer, or Python 3.10 with `tomli` installed. Use the same local Docker daemon across runs.

| Scope | Docker command | What it tests |
| --- | --- | --- |
| One standalone entry | `bin/run-tests docker 213` | The entry builds independently and runs its fixture offline. |
| Combined image only | `bin/run-tests docker all` | The runner tests every entry in the same image. |
| Full matrix | `bin/run-tests docker` | The runner tests each standalone image first and the combined image last. |
| Runner cleanup | `tests/test-runner-cleanup docker` | Small local builds exercise cleanup without downloading toolchains. This suite needs a statically linked `/bin/busybox` on the host. |

The runner compares the image catalog with `languages.json` byte for byte. It compares all active IDs with the recipes and the installed executable paths with the selected commands. It runs only the selected entries. Most fixtures compile once if needed, then run three times. Empty stdin must produce `hello, world`; `Ada` and `Grace` on stdin must produce `hello, Ada` and `hello, Grace`. The ordinary comparison includes the trailing newline.

Plain Text (`43`) copies the fixture text to stdout. SQL (`82`) feeds `script.sql` to SQLite on stdin. Each has one fixed-output check. Framework fixtures check the greeting and a successful test result. Specialized fixtures exercise features such as NumPy imports and communication between MPI processes. To rebuild the binary fixture for `44`, compile [main.asm](languages/assembly-nasm-2.14.02/main.asm) with entry `45` and copy the resulting `main` to `languages/executable/a.out`.

### Known Docker standalone failures

At commit `4ea520e` (Isolate `v2.7`), 94 of 101 Docker standalone tests passed. The seven failures below occurred before the Isolate pin changed. This run did not test the combined image or verify these entries with the newer pin. To rerun one entry, use `bin/run-tests docker <id>`.

| Entry | Where it failed | Diagnostic |
| --- | --- | --- |
| `204` Java 14 and `205` JUnit | Image build (resolved) | The OpenJDK source build failed on missing `.vardeps` files. Commit `f5b12f4` packages the upstream binary instead. Both standalone entries passed offline on Docker and rootful Podman. |
| `206` MPI C and `207` MPI C++ | Program startup after successful compilation | The old recipes rewrote the executable’s loader and mixed glibc versions. Both failed on `__clock_nanosleep, version GLIBC_PRIVATE`. The new recipes use the loader selected by the compiler and run the executable without patching it. MPI C passed the standalone Docker test with two processes. |
| `211` Bosque | First execution with empty stdin | The pinned compiler rejected `==` for strings in the fixture. The fixture now uses `name.empty()`. The wrapper also requests JSON output from the interpreter before extracting the result and reports parse errors on stderr. |
| `229` C# (.NET SDK 7) | SDK startup during `dotnet build` | Isolate returned `ENOSYS` for the file lock used by `NuGet-Migrations`. Skipping first-run setup exposed a second failure: MSBuild could not look up the sandbox user. The single-file recipe now invokes the SDK’s Roslyn compiler directly with the .NET 7 reference assemblies. |
| `230` C# (.NET SDK 8) | SDK startup and compilation (resolved) | The runtime could not load ICU, and Roslyn also needed OpenSSL on its library search path. The launcher now supplies both paths. The recipe compiles directly with Roslyn to avoid NuGet’s first-run lock in Isolate. The offline fixture checks Turkish casing and greeting output on Docker and rootful Podman. |

### Ownership, failure, and recovery

All runs share a host lock in `/var/lib/judge0-compilers-tests`. The first run can need `sudo` to create that directory for `root` and the `docker` group. A second runner waits for the lock. Each run recovers only records for its selected engine. If a Docker run finds a Podman record, it reports the path and leaves the record untouched.

Each image test has a unique tag. Its final image and test containers carry `judge0=true` and `org.judge0.compilers.test-id=<unique ID>`. Each container is removed when it exits, including the one that reads the catalog. The runner keeps a combined image until its entry checks end. It then removes resources for that test ID. It never uses `judge0` alone as permission to delete a resource.

An ordinary build or language failure is reported against its selection. After cleanup, the matrix can continue and returns a failing status at the end. In the combined image, a failed submission does not skip the remaining entries. A cleanup error stops the matrix and leaves the recovery record. After an interruption, the next run on the same engine attempts recovery before another build. The cleanup suite tests these paths and checks that unrelated labeled objects survive.

Test builds disable layer reuse, but the engine can retain shared build records. Removing a tag does not reclaim all engine storage. The runner does not prune shared storage, enforce a quota, or monitor free space. A build can fill the disk. If the engine reports a full disk, the runner attempts cleanup and stops the matrix.

## Change a recipe

1. Find the entry in [languages](languages). Preserve its public ID, name, source filename, and advertised version when changing an existing recipe. If you change a shared toolchain, identify the other entries that use it.
2. Put language installation in Nix. Use a pinned package when available, or update the custom package definition. Package any libraries, templates, or test frameworks needed on first use during the image build.
3. Update the compile and run recipes and the smallest fixture that exercises the change. Omit `compile` for an absent compile phase. Keep runtime commands independent of the network.
4. Run the standalone test on Docker. Read the execution catalog from a tagged build if the generated command is in doubt. For a toolchain change, verify the executable version in addition to the fixture output.
5. Test the combined image on Docker to make sure that the entries work together. If a shared change can affect other standalone builds, run the full Docker matrix.

## Judge0, credits, and support

Use the [hosted Judge0 API](https://rapidapi.com/hermanzdosilovic/api/judge0/pricing), follow the [self-hosting instructions](https://github.com/judge0/judge0/blob/master/CHANGELOG.md#deployment-procedure), or [contact the project](mailto:hermanz.dosilovic@gmail.com).

Judge0 uses [Isolate](https://github.com/ioi/isolate), licensed under [GPL v2](https://github.com/ioi/isolate/blob/master/LICENSE). Thanks to [Martin Mareš](https://github.com/gollux), [Bernard Blackham](https://github.com/bblackham), and the [Isolate contributors](https://github.com/ioi/isolate/graphs/contributors).

Support Judge0 through [Patreon](https://www.patreon.com/hermanzdosilovic), [PayPal](https://paypal.me/hermanzdosilovic), or [Revolut](https://pay.revolut.com/profile/hermancy5).

<a href="https://www.producthunt.com/posts/judge0-ide" target="_blank"><img src="https://api.producthunt.com/widgets/embed-image/v1/featured.svg?post_id=179885&theme=light" alt="Judge0 IDE on Product Hunt" height="43px" /></a>
<a href="https://patreon.com/hermanzdosilovic" target="_blank"><img src="https://c5.patreon.com/external/logo/become_a_patron_button@2x.png" alt="Become a patron" height="43px" /></a>
<a href="https://paypal.me/hermanzdosilovic" target="_blank"><img src="https://paypal.me/img/favicon/favicon-196x196.png" alt="Support Judge0 through PayPal" height="43px" /></a>
