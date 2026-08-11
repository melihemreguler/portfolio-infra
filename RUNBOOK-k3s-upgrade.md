# k3s upgrade runbook

Written 2026-08-10 for the jump from `v1.33.5+k3s1` to `v1.36.3+k3s1`.

## Why this is not a single command

**Kubernetes only supports one minor version per control-plane upgrade.** Going
straight from 1.33 to 1.36 is unsupported and can leave the API server unable to
read objects written by the older version. The path is:

```
v1.33.5  ->  v1.34.10+k3s1  ->  v1.35.7+k3s1  ->  v1.36.3+k3s1
```

Verify each step before starting the next.

**Downgrades are effectively one-way.** Kubernetes does not support downgrading
across a minor version. If step N breaks, rolling back means restoring the
datastore from backup *and* reinstalling the previous k3s version — not just
re-running the installer. That is why every step is preceded by a backup.

## The flag trap

The installer regenerates `/etc/systemd/system/k3s.service` from
`INSTALL_K3S_EXEC`. Two consequences:

1. **`--secrets-encryption` must not come back.** It was removed on 2026-08-10
   because the encryption config stored in the datastore has an empty key list
   (`aescbc.keys: []`) and still does. If the flag returns, the API server fails
   to parse the config and k3s crash-loops — exactly the outage of 2026-08-10.
   Always pass `INSTALL_K3S_EXEC` explicitly so nothing is inherited.

2. **This is the moment to fix the kubeconfig mode.** The service currently
   carries `--write-kubeconfig-mode=644`, which makes a cluster-admin credential
   world-readable. Passing `600` in `INSTALL_K3S_EXEC` makes the fix permanent
   at no extra cost.

## Pre-flight (once, before the first step)

```bash
# 1. Fresh encrypted vault backup
/usr/local/sbin/vaultwarden-backup.sh

# 2. Datastore snapshot, encrypted (it holds every cluster secret in plaintext
#    since secrets-encryption is off). sqlite3 ".backup" is consistent against a
#    live database, so k3s does not need to be stopped -- and a plain cp would be
#    unsafe anyway, because kine runs in WAL mode.
sqlite3 /var/lib/rancher/k3s/server/db/state.db ".backup '/root/pre-upgrade-state.db'"
gpg --batch --yes --trust-model always \
    --recipient A606F52096996D7FED2BCA38CE6FAC61BF3E2164 \
    --output /root/pre-upgrade-state.db.gpg --encrypt /root/pre-upgrade-state.db
shred -u /root/pre-upgrade-state.db

# 3. SSH must survive a restart -- ssh.socket, not ssh.service, is the enabled unit
systemctl is-enabled ssh.socket        # must print: enabled

# 4. Helm must know about Traefik, or the bundled-chart upgrade fails
kubectl -n kube-system get secret --field-selector type=helm.sh/release.v1
```

Do not proceed unless step 3 prints `enabled` and step 4 lists a release.

## One upgrade step

Substitute `$VER` with the next version in the chain.

```bash
export KUBECONFIG=~/.kube/k3s-config
VER=v1.34.10+k3s1     # then v1.35.7+k3s1, then v1.36.3+k3s1

curl -sfL https://get.k3s.io \
  | INSTALL_K3S_VERSION="$VER" \
    INSTALL_K3S_EXEC="server --write-kubeconfig-mode=600" sh -
```

Then verify, in this order:

```bash
systemctl is-active k3s                                   # active
grep -c secrets-encryption /etc/systemd/system/k3s.service # must be 0
kubectl get nodes                                          # Ready, new version
kubectl get pods -A | grep -vE 'Running|Completed'         # ideally empty
curl -s -o /dev/null -w '%{http_code}\n' https://vault.melihemre.dev/api/config
curl -s -o /dev/null -w '%{http_code}\n' https://melihemre.dev
kubectl -n kube-system get svc traefik \
  -o jsonpath='{.spec.externalTrafficPolicy}{"\n"}'        # Local
```

`externalTrafficPolicy` stays `Local` because it lives in the HelmChartConfig at
`/var/lib/rancher/k3s/server/manifests/traefik-config.yaml`, not in a manual
patch. If it ever reads `Cluster` again, that file is missing.

## After the final step

```bash
# Pod UIDs changed, so the container log paths fail2ban globs changed too.
# fail2ban expands globs only at start.
systemctl restart fail2ban
fail2ban-client status vaultwarden      # File list must show the new pod's log
```

Then unlock the vault from a client and confirm items load.

## If a step fails

The workloads are unaffected by a failed *install*; the danger is a k3s that
starts but misbehaves. In that case:

```bash
systemctl stop k3s
gpg --decrypt /root/pre-upgrade-state.db.gpg > /var/lib/rancher/k3s/server/db/state.db
chmod 600 /var/lib/rancher/k3s/server/db/state.db
curl -sfL https://get.k3s.io \
  | INSTALL_K3S_VERSION="<previous version>" \
    INSTALL_K3S_EXEC="server --write-kubeconfig-mode=600" sh -
```

Decrypting requires the GPG private key, which lives on the workstation — so do
not attempt a restore from the server alone.

## Outcome, 2026-08-11

The chain was executed as written. All three steps came up clean on the first
attempt; nothing had to be rolled back.

| | |
|---|---|
| k3s | **v1.36.3+k3s1** (from v1.33.5+k3s1) |
| externalTrafficPolicy | Local, held through all three upgrades via HelmChartConfig |
| secrets-encryption | stayed off — the flag never came back |
| kubeconfig mode | 600, now permanent in `k3s.service` |
| fail2ban | restarted afterwards; the vaultwarden jail re-globbed onto the new pod's log |

Encrypted datastore snapshots from each step are on the server as
`/root/pre-upgrade-state.db.gpg` (pre-1.34), `/root/pre-135-state.db.gpg` and
`/root/pre-136-state.db.gpg`. They are only decryptable with the offline GPG
key. Delete them once the cluster has soaked for a week.

## Known-good state before this run (2026-08-10)

| | |
|---|---|
| k3s | v1.33.5+k3s1 |
| Traefik chart | 34.2.1+up34.2.0, helm release present |
| externalTrafficPolicy | Local (via HelmChartConfig) |
| secrets-encryption | off, datastore config still has an empty key list |
| kubeconfig mode | 600 on disk, 644 in k3s.service until this upgrade |
