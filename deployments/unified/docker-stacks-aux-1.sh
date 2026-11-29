# - The Ubuntu 26.04 image ships Canonical's Pebble service manager as a bare
#   /usr/bin/pebble, owned by no package, so `apt-get upgrade` cannot patch it.
#   The images start with tini and never run it, so remove it
rm -rf /usr/bin/pebble /var/lib/pebble
echo "en_US.UTF-8 UTF-8" > /etc/locale.gen
echo "C.UTF-8 UTF-8" >> /etc/locale.gen
locale-gen

chmod a+rx /usr/local/bin/fix-permissions

# Enable prompt color in the skeleton .bashrc before creating the default NB_USER
# hadolint ignore=SC2016
sed -i 's/^#force_color_prompt=yes/force_color_prompt=yes/' /etc/skel/.bashrc
echo 'eval "$(conda shell.bash hook)"' >> /etc/skel/.bashrc

# Delete existing user with UID="${NB_UID}" if it exists
if id -un "${NB_UID}" >/dev/null 2>&1; then
    userdel --remove "$(id -un "${NB_UID}")";
fi

# Create "${NB_USER}" user (`jovyan` by default) with UID="${NB_UID}" (`1000` by default) and in the 'users' group
# and make sure these dirs are writable by the `users` group.
echo "auth requisite pam_deny.so" >> /etc/pam.d/su
useradd --no-log-init --create-home --shell /bin/bash --uid "${NB_UID}" --no-user-group "${NB_USER}"
mkdir -p "${CONDA_DIR}"
chown "${NB_USER}:${NB_GID}" "${CONDA_DIR}"
chmod g+w /etc/passwd
fix-permissions "${CONDA_DIR}"
fix-permissions "/home/${NB_USER}"

# Pre-create the cache dir owned by the user, macOS Rosetta junk can then only appear inside it
rm -rf "/home/${NB_USER}/.cache/"
mkdir -p "/home/${NB_USER}/.cache"
chown "${NB_USER}:${NB_GID}" "/home/${NB_USER}/.cache"

# Setup work directory for backward-compatibility
mkdir "/home/${NB_USER}/work"
fix-permissions "/home/${NB_USER}"

chmod a+rx /usr/local/bin/*

# Create dirs for startup hooks
mkdir /usr/local/bin/start-notebook.d
mkdir /usr/local/bin/before-notebook.d

# Fix permissions on /etc/jupyter as root
fix-permissions /etc/jupyter/
rm -rf "/home/${NB_USER}/.cache/rosetta"

# Install AWS CLI v2
curl -fsSL https://awscli.amazonaws.com/v2/install.sh | sudo bash -s -- --system

jupyter server --generate-config
fix-permissions "${CONDA_DIR}"
fix-permissions "/home/${NB_USER}"
