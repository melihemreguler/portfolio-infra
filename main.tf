terraform {
  required_version = ">= 1.0"

  required_providers {
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
  }
}

# Hetzner sunucusu için SSH bağlantı bilgileri.
#
# Sunucu adresi bilerek burada sabit değil: bu repo public ve IP'yi yayınlamak,
# saldırgana "şu adreste k3s ve parola kasası var" haritasını hediye eder.
# Gerçek değer git'e girmeyen terraform.tfvars dosyasından okunur.
variable "server_ip" {
  description = "Hetzner sunucusunun public IP adresi"
  type        = string
}

variable "ssh_user" {
  description = "SSH kullanıcısı"
  type        = string
  default     = "root"
}

variable "ssh_key_path" {
  description = "SSH private key yolu"
  type        = string
  default     = "~/.ssh/hetzner-dedicated"
}

locals {
  server_ip    = var.server_ip
  ssh_user     = var.ssh_user
  ssh_key_path = var.ssh_key_path
}

# K3s kurulumu için null resource
resource "null_resource" "k3s_install" {
  connection {
    type        = "ssh"
    user        = local.ssh_user
    host        = local.server_ip
    private_key = file(pathexpand(local.ssh_key_path))
  }

  # K3s kurulum scripti
  provisioner "file" {
    source      = "${path.module}/scripts/install-k3s.sh"
    destination = "/tmp/install-k3s.sh"
  }

  # K3s kurulumunu çalıştır
  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/install-k3s.sh",
      "/tmp/install-k3s.sh"
    ]
  }

  # K3s config dosyasını yerel makineye indir
  provisioner "local-exec" {
    command = "mkdir -p ~/.kube && ssh -i ${local.ssh_key_path} -o StrictHostKeyChecking=no ${local.ssh_user}@${local.server_ip} 'cat /etc/rancher/k3s/k3s.yaml' | sed 's/127.0.0.1/${local.server_ip}/g' > ~/.kube/k3s-config"
  }

  triggers = {
    always_run = timestamp()
  }
}

# Kubeconfig bilgisini çıktı olarak ver
output "kubeconfig_path" {
  value       = "~/.kube/k3s-config"
  description = "K3s cluster için kubeconfig dosya yolu"
}

output "server_ip" {
  value       = local.server_ip
  description = "K3s cluster sunucu IP adresi"
}

output "kubectl_command" {
  value       = "kubectl --kubeconfig ~/.kube/k3s-config get nodes"
  description = "Cluster'a bağlanmak için kubectl komutu"
}
