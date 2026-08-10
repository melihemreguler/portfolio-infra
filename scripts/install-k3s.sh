#!/bin/bash
set -e

echo "================================"
echo "K3s Kurulumu Başlıyor..."
echo "================================"

# Sistem güncellemeleri
echo "1. Sistem güncelleniyor..."
apt-get update -qq

# Gerekli paketler
echo "2. Gerekli paketler kuruluyor..."
apt-get install -y curl wget apt-transport-https ca-certificates

# K3s kurulumu
echo "3. K3s kuruluyor..."
# 600, not 644: /etc/rancher/k3s/k3s.yaml contains a cluster-admin client
# certificate. World-readable means any local process running as any user owns
# the whole cluster -- including the namespace holding the password vault.
# Everything here runs as root, so 600 costs nothing.
curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="server --write-kubeconfig-mode=600" sh -

# K3s servisinin çalıştığından emin ol
echo "4. K3s servisi kontrol ediliyor..."
systemctl enable k3s
systemctl start k3s
sleep 10

# K3s durumunu kontrol et
echo "5. K3s durumu kontrol ediliyor..."
kubectl get nodes

# Firewall kuralları (optional - eğer UFW kullanıyorsanız)
if command -v ufw &> /dev/null; then
    echo "6. Firewall kuralları ayarlanıyor..."
    ufw allow 6443/tcp  # Kubernetes API
    ufw allow 443/tcp   # HTTPS
    ufw allow 80/tcp    # HTTP
fi

echo "================================"
echo "K3s Kurulumu Tamamlandı! ✓"
echo "================================"
echo "Cluster bilgileri:"
kubectl cluster-info
echo ""
echo "Node durumu:"
kubectl get nodes -o wide
