# OpenHarmony 5.0.0 + hvigor CI build

Minimal Stage-model HAP project built entirely on GitHub Actions.

| item | value |
|---|---|
| SDK | OpenHarmony 5.0.0 Release (API 12), linux x64 |
| SDK package | `ohos-sdk-windows_linux-public.tar.gz` from `repo.huaweicloud.com` |
| hvigor | `@ohos/hvigor` 5.2.2 + `@ohos/hvigor-ohos-plugin` 5.2.2 |
| registry | `https://repo.harmonyos.com/npm/` |
| modelVersion | `5.0.0` |
| compatibleSdkVersion | `5.0.0(12)` |
| Node | 20 |
| JDK | 17 (temurin) |
| output | unsigned HAP (no signing config) |

## Run

Actions -> `build-hap` -> Run workflow.

The SDK (~2.5 GB) is downloaded once and kept in the Actions cache
(`ohos-sdk-5.0.0.71-linux`), so re-runs skip the download.

Artifacts:

* `hap-debug` - built HAP files
* `build-logs` - hvigor logs
* `sdk-tree` - top level layout of the extracted SDK (for debugging)

## Why unsigned

`signingConfigs` is intentionally empty. hvigor produces an unsigned HAP;
signing needs a certificate/profile pair which should never live in a repo.
