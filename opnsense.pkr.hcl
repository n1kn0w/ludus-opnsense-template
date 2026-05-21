variable "iso_file" {
  type    = string
  # Pre-extracted DVD ISO on the Proxmox host. See README.md for the one-shot
  # prep command (bzip2 -d of the upstream .iso.bz2). Path is in Proxmox
  # storage-volume notation: "<storage>:iso/<filename>".
  default = "local:iso/OPNsense-26.1.6-dvd-amd64.iso"
}

# pve "OS type" hint. FreeBSD-based; "other" is the safe choice.
variable "os" {
  type    = string
  default = "other"
}

variable "vm_cpu_cores" {
  type    = string
  default = "2"
}

variable "vm_disk_size" {
  type    = string
  default = "20G"
}

variable "vm_memory" {
  type    = string
  # Must be >= 3000MB during install. The live image refuses to clone to disk
  # with less RAM and pops up a "Proceed anyway" dialog otherwise — easier to
  # skip the dialog entirely by sizing the build VM correctly.
  default = "3072"
}

variable "vm_name" {
  type    = string
  default = "opnsense-26-1-x64-template"
}

variable "root_password" {
  type      = string
  default   = "opnsense"
  sensitive = true
}

# Ludus-injected variables (must be present in every template)
variable "proxmox_url" {
  type = string
}
variable "proxmox_host" {
  type = string
}
variable "proxmox_username" {
  type = string
}
variable "proxmox_password" {
  type      = string
  sensitive = true
}
variable "proxmox_storage_pool" {
  type = string
}
variable "proxmox_storage_format" {
  type = string
}
variable "proxmox_skip_tls_verify" {
  type = bool
}
variable "proxmox_pool" {
  type = string
}
variable "iso_storage_pool" {
  type = string
}
variable "ansible_home" {
  type = string
}
variable "ludus_nat_interface" {
  type = string
}

locals {
  template_description = "OPNsense 26.1 template built ${legacy_isotime("2006-01-02 03:04:05")} root password => opnsense (DVD installer driven via boot_command)"
}

source "proxmox-iso" "opnsense" {
  # Drive the OPNsense bsdinstall TUI. Timings are conservative; raise the
  # waits if a slow Proxmox node misses keystrokes.
  # Calibrated against OPNsense 26.1.6 DVD installer (validated by manually
  # driving the TUI screen-by-screen via `qm sendkey`). Every wait is sized
  # for a fresh build VM on a reasonably fast Proxmox host; raise the values
  # if a slow node misses keystrokes.
  boot_command = [
    # FreeBSD bootloader (10s auto-boot) + live system → "login:" prompt.
    "<wait45s>",
    "installer<enter>",
    "<wait5s>",
    "opnsense<enter>",

    # Keymap dialog: "Continue with default keymap" is the default action.
    "<wait20s>",
    "<enter>",

    # Task menu (OPNsense 26.x): "Install (ZFS)" is the FIRST item and
    # default-highlighted. We want UFS, which is the second item.
    "<wait3s>",
    "<down><enter>",

    # Disk selection: a single-select radio list with vtbd0 highlighted and
    # <OK> as default focus. A bare <enter> confirms the selection — sending
    # <spacebar> here does nothing useful and breaks the flow.
    "<wait5s>",
    "<enter>",

    # "Last Chance!" confirmation: <NO> is the default, <tab> moves to YES.
    "<wait3s>",
    "<tab><enter>",

    # Install copy + verify + prep target. Took ~3-4 min on test host; pad
    # heavily because if we type into a still-busy installer we land in the
    # middle of an installation-progress dialog.
    "<wait6m>",

    # Final Configuration menu: "Root Password" is the FIRST item and
    # default-highlighted.
    "<enter>",
    "<wait3s>",
    "${var.root_password}<enter>",
    "<wait3s>",
    "${var.root_password}<enter>",

    # Back at Final Configuration; "Complete Install" is the second item.
    "<wait3s>",
    "<down><enter>",

    # Installation Complete dialog: "Reboot now" is highlighted, "Halt now"
    # is the second item. We pick Halt so the VM powers off cleanly — with
    # communicator="none", Packer detects shutdown and templates the VM.
    "<wait3s>",
    "<down><enter>",
  ]
  boot_key_interval = "60ms"
  boot_wait         = "5s"

  boot_iso {
    type              = "ide"
    iso_file          = "${var.iso_file}"
    unmount           = true
    keep_cdrom_device = false
  }

  # OPNsense's WAN interface (which is what the NAT bridge becomes) has no
  # SSH or admin access by default, so Packer can't connect post-install.
  # Skip the communicator and let Packer template the VM as soon as the
  # build VM powers off (boot_command ends with "Halt now").
  communicator = "none"

  cores           = "${var.vm_cpu_cores}"
  cpu_type        = "host"
  scsi_controller = "virtio-scsi-single"

  disks {
    disk_size    = "${var.vm_disk_size}"
    format       = "${var.proxmox_storage_format}"
    storage_pool = "${var.proxmox_storage_pool}"
    type         = "virtio"
    discard      = true
    io_thread    = true
  }

  pool                     = "${var.proxmox_pool}"
  insecure_skip_tls_verify = "${var.proxmox_skip_tls_verify}"
  memory                   = "${var.vm_memory}"

  network_adapters {
    bridge = "${var.ludus_nat_interface}"
    model  = "virtio"
  }

  node                 = "${var.proxmox_host}"
  os                   = "${var.os}"
  password             = "${var.proxmox_password}"
  proxmox_url          = "${var.proxmox_url}"
  template_description = "${local.template_description}"
  username             = "${var.proxmox_username}"
  vm_name              = "${var.vm_name}"

  task_timeout = "20m"
}

build {
  sources = ["source.proxmox-iso.opnsense"]
}
