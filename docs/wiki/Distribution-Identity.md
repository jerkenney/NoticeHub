# Distribution identity

NoticeHub is an independent product. One source tree can produce separately identified distributions; it does not migrate existing installations between them.

| Component | Independent default |
| --- | --- |
| Product name | NoticeHub |
| Application path | `/Applications/NoticeHub.app` |
| Bundle ID | `com.cletechguy.noticehub` |
| Helper and queue parent | `/Library/NoticeHub/com.cletechguy.noticehub` |
| Installed app executable (internal) | `noticehub-app` |
| Helper executable | `noticehub-cli` |
| Root3 extension ID | `noticehub-unread` |
| Root3 status script | `/Library/Management/Scripts/noticehub-root3-status.sh` |

The bundle identifier is namespaced under the publisher’s domain. Confirm which Developer ID team is authorized to distribute it before signing a release. Confirm the intended installed name, update policy and architecture targets. Signing with an available certificate is not authorization to release under that identity. See [Apple's distribution guidance](https://developer.apple.com/documentation/Xcode/preparing-your-app-for-distribution).

Do not replace a deployed build's identity or use generic packages as its upgrade. The bundle ID controls notification permissions and history; the helper, queue, receipts and daemon have their own matching identifiers. Use a separate review app name, bundle identifier and generated paths for any side-by-side test. If two products target the same application path, do not install one over the other. A later migration would need its own plan and testing.

For public source distribution, use a separately reviewed clean snapshot. Do not expose old deployment records, private logs or unrelated Git metadata. Preserve the existing license and attribution.
