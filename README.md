# Ludus template — OPNsense 26.1

Pilote l'installeur OPNsense (DVD ISO) via `boot_command` Packer.
Aucun provisioner Ansible ; le template sort en "fresh install" prêt à
être cloné par Ludus.

## Prérequis (à faire une seule fois sur l'hôte Proxmox)

OPNsense ne distribue l'ISO qu'en `.iso.bz2`. Proxmox ne décompresse pas
les ISO, il faut donc le faire à la main puis le déposer dans le storage
ISO Proxmox (par défaut `local:iso`).

Sur l'hôte Proxmox (en root) :

```bash
cd /var/lib/vz/template/iso
VERSION=26.1.6
URL="https://mirror.uvensys.de/opnsense/releases/26.1/OPNsense-${VERSION}-dvd-amd64.iso.bz2"
SHA="6ba3633d9c0f96d82c792015a45f4b8aac45ea8fa2bdba3c5e534d0c90a4f08c"

curl -fLO "$URL"
echo "${SHA}  OPNsense-${VERSION}-dvd-amd64.iso.bz2" | sha256sum -c -
bzip2 -d "OPNsense-${VERSION}-dvd-amd64.iso.bz2"
ls -lh "OPNsense-${VERSION}-dvd-amd64.iso"
```

Si tu changes de version, mets à jour la variable `iso_file` dans
`opnsense.pkr.hcl` ou passe-la en ligne de commande via
`ludus templates build` (Ludus n'expose pas `-var` directement — édite
le fichier).

## Ajout et build

```bash
ludus templates add -d ./opnsense
ludus templates build
ludus templates status     # suivi
ludus templates logs       # logs packer
```

Le template s'appelle `opnsense-26-1-x64-template` une fois construit.

## Crédentiels par défaut après build

- console root : `root` / `opnsense` (modifié pendant l'install via
  `boot_command`)
- WebGUI LAN : `root` / `opnsense` (config par défaut OPNsense, LAN sur
  192.168.1.1)
- SSH : désactivé par défaut

## Notes de fragilité

L'installeur OPNsense est piloté par keystrokes. Si la version DVD
change l'ordre des écrans, il faut ajuster `boot_command`. Les `<wait*>`
sont conservateurs ; sur un Proxmox lent, augmenter `<wait4m>` (copie
fichiers) si l'install n'a pas le temps de finir avant les keystrokes
suivants.

Avec `communicator = "none"`, Packer n'attend pas de SSH ; il convertit
la VM en template dès que Packer estime le build terminé (fin de
`boot_command` + power off). Si la VM est encore en train de booter
après l'install, ajoute du `<wait>` à la fin de `boot_command`.
