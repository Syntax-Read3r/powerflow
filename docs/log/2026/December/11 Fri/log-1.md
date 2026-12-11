# PowerFlow 5.2.1

Prepared the Proxmox patch release. Clone revalidation checks current storage capacity against
provisioned disk sizes. Lifecycle verification reads current power state on the VM’s node, with
bounded retries. Storage tables use 64-bit capacity arithmetic, and confirmation previews omit
empty warnings.

Regression fixtures use synthetic data and simulate Proxmox mutations.
