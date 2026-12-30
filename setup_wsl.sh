#!/usr/bin/env bash
# Install Java and Nextflow into $HOME -- no sudo, no system packages.
# Run inside WSL:  bash setup_wsl.sh
set -euo pipefail

TOOLS="$HOME/tools"
mkdir -p "$TOOLS" "$HOME/bin"

# ---------------------------------------------------------------
# Java 21 (Nextflow needs 17+)
# ---------------------------------------------------------------
if [ ! -x "$TOOLS/jdk/bin/java" ]; then
  echo ">> downloading Temurin JDK 21"
  url="https://api.adoptium.net/v3/binary/latest/21/ga/linux/x64/jdk/hotspot/normal/eclipse"
  curl -fsSL --retry 3 -o /tmp/jdk.tar.gz "$url"
  rm -rf "$TOOLS/jdk" && mkdir -p "$TOOLS/jdk"
  tar -xzf /tmp/jdk.tar.gz -C "$TOOLS/jdk" --strip-components=1
  rm -f /tmp/jdk.tar.gz
fi
export JAVA_HOME="$TOOLS/jdk"
export PATH="$JAVA_HOME/bin:$HOME/bin:$PATH"
echo ">> java: $(java -version 2>&1 | head -1)"

# ---------------------------------------------------------------
# Nextflow
# ---------------------------------------------------------------
if [ ! -x "$HOME/bin/nextflow" ]; then
  echo ">> installing Nextflow"
  # The installer writes ./nextflow into the CURRENT directory, so run it
  # from the directory we want it in.
  ( cd "$HOME/bin" && curl -fsSL https://get.nextflow.io | bash )
fi
echo ">> nextflow: $(nextflow -v 2>&1)"

# ---------------------------------------------------------------
# Miniforge -- provides conda, which Nextflow uses to build a small
# software environment per pipeline step. Used instead of Docker because
# Docker Desktop needs interactive first-run setup on Windows.
# ---------------------------------------------------------------
if [ ! -x "$TOOLS/miniforge/bin/conda" ]; then
  echo ">> downloading Miniforge"
  curl -fsSL --retry 3 -o /tmp/miniforge.sh \
    "https://github.com/conda-forge/miniforge/releases/latest/download/Miniforge3-Linux-x86_64.sh"
  bash /tmp/miniforge.sh -b -p "$TOOLS/miniforge"
  rm -f /tmp/miniforge.sh
fi
export PATH="$TOOLS/miniforge/bin:$PATH"
echo ">> conda: $(conda --version)"

# ---------------------------------------------------------------
# Make it permanent for interactive shells
# ---------------------------------------------------------------
# Write the environment to its own file and source it from ~/.profile.
# NOT ~/.bashrc: Ubuntu's .bashrc returns early for non-interactive shells,
# so anything added there is invisible to `bash -lc` and to scripts.
cat > "$HOME/.nextflow_env" <<'ENVEOF'
export JAVA_HOME="$HOME/tools/jdk"
export PATH="$JAVA_HOME/bin:$HOME/tools/miniforge/bin:$HOME/bin:$PATH"
export NXF_HOME="$HOME/.nextflow"
export NXF_CONDA_CACHEDIR="$HOME/.nextflow-conda"
ENVEOF

for rc in "$HOME/.profile" "$HOME/.bashrc"; do
  [ -f "$rc" ] || touch "$rc"
  if ! grep -qF ".nextflow_env" "$rc"; then
    printf '\n[ -f "$HOME/.nextflow_env" ] && . "$HOME/.nextflow_env"\n' >> "$rc"
    echo ">> sourced .nextflow_env from $(basename "$rc")"
  fi
done

echo ">> setup complete"
