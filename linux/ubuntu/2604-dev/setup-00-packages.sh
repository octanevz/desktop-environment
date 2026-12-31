#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Updates the OS and installs required packages
# - Sets an English UI with German date, number and paper formats
# - Installs Oh My Zsh with the autosuggestions, syntax highlighting and
#   fzf-tab plugins
# - Sets Zsh as the default shell
# - Sets up Zsh with the files in config/shell: PATH, the aliases, atuin as the
#   Ctrl-R history, zoxide as the z directory jumper, the keys of fzf, direnv,
#   nvm and bat for man pages. Login shells, also of Bash, get the same PATH
# - Installs the LazyVim prerequisites (ripgrep, fd, fzf, the Nerd Font
#   symbols and friends)
# - Installs MesloLGM Nerd Font Mono, the terminal font. A font that is there
#   already is only moved to a newer release after a question, which
#   UPDATE_FONTS=1 or 0 answers beforehand
# - Shims fdfind as fd and batcat as bat in ~/.local/bin
# - Downloads the tldr pages
# - Installs the VMware guest tools for the desktop (open-vm-tools-desktop)
#   in a VMware virtual machine, or the proprietary drivers on bare metal
# - Removes the Firefox snap, only when asked to with REMOVE_FIREFOX_SNAP=1
# - Stops at the first part that fails; the next run continues from there
# - Reboots the system after installation
# =============================================================================

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
setup_begin "$@"
log_run "$@"
stop_at_failure
need_desktop

# Only the fonts that are complete are asked about. The others are installed
# in any case. On a fresh system there is neither a font nor curl.
if is_there curl; then
    offer FONTS "the Nerd Fonts" "$(nerd_fonts_version complete)" ryanoasis/nerd-fonts "over 100 MB"
else
    UPDATE_FONTS="${UPDATE_FONTS:-0}"
fi
sudo_keepalive

# Nothing between here and the end leaves the machine untouched - it installs
# packages straight away - so the completion marker goes now.
setup_invalidate

# -----------------------------------------------------------------------------
# Enable the universe component
# -----------------------------------------------------------------------------
# universe carries btop, eza, ripgrep, the GNOME tweak tools and friends;
# everything else below is in main. Ubuntu Desktop enables universe out of
# the box, so this is a no-op there; it matters on an install that was trimmed
# to main. -n skips the apt update add-apt-repository would otherwise run -
# the next section updates once for everything.
step "Install the packages"
enable_universe() {
    log "Enabling the universe component..."
    sudo apt install -y software-properties-common
    sudo add-apt-repository -y -n universe
}
attempt "the universe component" enable_universe

# -----------------------------------------------------------------------------
# Update OS and install some required packages
# -----------------------------------------------------------------------------
# Which ones, and what the less obvious of them are for, is in lists.sh.
#
# --error-on=any, because apt update otherwise exits with 0 even when it could
# not reach a package source. The other scripts pass it as well. There are no
# keys to renew yet on the first run.
log "Updating the OS and installing the required packages..."
renew_apt_keys
attempt "the package lists - sudo apt update" sudo apt update -y --error-on=any
attempt "the system update - sudo apt upgrade" sudo apt upgrade -y

# apt installs all of them or none, and names the one it does not know, after a
# package was renamed for example.
attempt "the packages" sudo apt install -y "${APT_PACKAGES[@]}"

remove_unused_packages() {
    sudo apt autoremove -y
    sudo apt clean -y
}
attempt "removing unused packages - sudo apt autoremove" remove_unused_packages

# -----------------------------------------------------------------------------
# Configure the locale
# -----------------------------------------------------------------------------
# English interface, German formats. LANG and LANGUAGE stay en_US so menus,
# messages and man pages are English, while the categories below switch to
# de_DE for dates, 24-hour time, decimal commas, A4 paper, metric units and
# Monday as the first day of the week.
#
# FORMAT_CATEGORIES is exactly the set GNOME's own Formats setting overrides.
# The categories NOT listed - LC_CTYPE, LC_COLLATE, LC_MESSAGES, LC_NAME and
# LC_IDENTIFICATION - are deliberately left to follow LANG, and that is what
# keeps the interface English.
#
# Know one side effect before keeping LC_NUMERIC: a comma becomes the decimal
# separator for every program in the session, so "printf '%.2f' 1234.56" fails
# and tools that parse numbers in the C format can misread them. Remove
# LC_NUMERIC from the list if that gets in the way; nothing else here depends
# on it.
configure_locale() {
    step "Configure the locale"
    FORMAT_CATEGORIES=(
        LC_ADDRESS
        LC_MEASUREMENT
        LC_MONETARY
        LC_NUMERIC
        LC_PAPER
        LC_TELEPHONE
        LC_TIME
    )

    log "Configuring the locale ($UI_LOCALE interface, $FORMATS_LOCALE formats)..."

    # Both locales are made available, not just the German one: update-locale
    # validates every value it is given and refuses the entire call if any of
    # them is missing, so assuming the installer already produced en_US.UTF-8
    # would make this fail on an install done in another language.
    #
    # Ubuntu locales come from language packs, not from /etc/locale.gen: each
    # language-pack-XX-base registers its locales in
    # /var/lib/locales/supported.d and compiles them, and GNOME's Formats list
    # only offers regions whose language pack is installed. So the pack for
    # each locale's language is installed first, which also brings the
    # translations.
    #
    # Do NOT edit /etc/locale.gen and run a bare "locale-gen" instead. Ubuntu's
    # locale-gen pipes that file through "sort -u", and under the en_US.UTF-8
    # collation the template line "# de_DE.UTF-8 UTF-8" compares equal to the
    # real entry "de_DE.UTF-8 UTF-8". sort keeps the first of the two - the
    # comment - and the locale is silently never generated. Called with the
    # locale names as arguments, locale-gen resolves them against
    # /usr/share/i18n/SUPPORTED itself, compiles them and keeps the archive,
    # which is the form used here after the packs, as a belt-and-braces step.
    LANGUAGE_PACKS=()
    for locale_name in "$UI_LOCALE" "$FORMATS_LOCALE"; do
        LANGUAGE_PACKS+=("language-pack-${locale_name%%_*}-base")
    done
    log "  Installing the language packs (${LANGUAGE_PACKS[*]})..."
    sudo apt install -y "${LANGUAGE_PACKS[@]}"

    log "  Generating the locales..."
    sudo locale-gen "$UI_LOCALE" "$FORMATS_LOCALE"

    # The same check update-locale performs, so a missing locale is reported
    # here by name rather than as a rejected update-locale call further down.
    # locale exits with 0 either way; what gives a missing one away is the
    # error it prints.
    for locale_name in "$UI_LOCALE" "$FORMATS_LOCALE"; do
        if [ -n "$(LC_ALL="$locale_name" locale charmap 2>&1 > /dev/null)" ]; then
            echo "The locale $locale_name is not available after locale-gen." >&2
            echo "Check the locale-gen output above; 'locale -a' lists what exists." >&2
            return 1
        fi
    done

    # update-locale writes /etc/locale.conf (Ubuntu 26.04 links the old
    # /etc/default/locale to it), which PAM puts into the environment of every
    # login - terminals, SSH sessions and cron alike.
    LOCALE_ASSIGNMENTS=(
        "LANG=$UI_LOCALE"
        "LANGUAGE=${UI_LOCALE%%.*}:${UI_LOCALE%%_*}"
    )
    for category in "${FORMAT_CATEGORIES[@]}"; do
        LOCALE_ASSIGNMENTS+=("$category=$FORMATS_LOCALE")
    done

    sudo update-locale "${LOCALE_ASSIGNMENTS[@]}"
    log "  Wrote /etc/locale.conf."

    # GNOME does not take its formats from /etc/locale.conf: gnome-session
    # exports the same categories from its own Formats setting, so that has to
    # be set as well or the desktop session would quietly override what was
    # just written. The two are set from the same variables above, so they
    # cannot drift.
    #
    # The schema is org.gnome.system.locale, but the dconf path behind it is
    # the legacy /system/locale/ - NOT /org/gnome/system/locale/ - which is why
    # the write below names that path. It is written with dconf rather than
    # gsettings set: gsettings exits 0 even when it could not reach dconf (it
    # only prints a warning), so its status says nothing, whereas dconf write
    # fails properly and says why. Both tools need the session bus to write.
    #
    # Without GNOME, in a container for tests, there is nothing to set. The
    # list is read on its own, so that a gsettings that fails is noticed.
    local schemas=""
    if command -v gsettings > /dev/null 2>&1; then
        schemas="$(gsettings list-schemas)"
    fi
    if grep -qx "org.gnome.system.locale" <<< "$schemas"; then
        dconf write /system/locale/region "'$FORMATS_LOCALE'" ||
            failed "the GNOME formats, the key /system/locale/region"
        log "  Set the GNOME Formats region to $FORMATS_LOCALE."
    else
        log "  No GNOME schemas found - skipping the desktop Formats setting."
    fi

    log "  Log out and back in for the new locale to take effect."
}
attempt "the locale" configure_locale

# -----------------------------------------------------------------------------
# Install Oh My Zsh and plugins
# -----------------------------------------------------------------------------
step "Install Oh My Zsh and plugins"

# The lines for .zshrc that follow need the file its installer creates. It
# would also move an existing one aside, so nothing is written to it before.
#
# Its installer can break off at two points. Without a complete directory, it
# would refuse to go on, so what is there is moved aside. With one but without
# .zshrc, only its last step is missing: .zshrc is a copy of the template.
install_oh_my_zsh() {
    local dir="$HOME/.oh-my-zsh" template
    template="$dir/templates/zshrc.zsh-template"
    if [ -e "$dir" ] && { [ ! -f "$dir/oh-my-zsh.sh" ] || [ ! -f "$template" ]; }; then
        log "Oh My Zsh is not complete in $dir."
        move_aside "$dir"
    fi
    if [ -e "$dir" ]; then
        log "Oh My Zsh is already installed at $dir. Skipping installation."
        if [ ! -e "$HOME/.zshrc" ]; then
            replace_file "$HOME/.zshrc" < "$template"
            log "Created $HOME/.zshrc from its template."
        fi
    else
        log "Installing Oh My Zsh..."
        run_installer sh https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh --unattended
    fi
}
attempt "Oh My Zsh" install_oh_my_zsh

# Set Zsh as the default shell. Through sudo rather than plain chsh: chsh
# authenticates on its own and would ask for the password a second time,
# where sudo is covered by the timestamp sudo_keepalive primed at the start.
set_login_shell() {
    need zsh
    if [ "$(getent passwd "$USER" | cut -d: -f7)" != "$(command -v zsh)" ]; then
        log "Setting Zsh as the default shell..."
        sudo chsh -s "$(command -v zsh)" "$USER"
    else
        log "Zsh is already the default shell."
    fi
}
attempt "Zsh as the default shell" set_login_shell

# The plugins go under Oh My Zsh's custom directory, resolved through
# ZSH_CUSTOM the way setup-01-devtools.sh places the completions and
# update-all.sh looks the plugins up again - the three have to agree, or a
# machine with ZSH_CUSTOM set would have update-all.sh never find what was
# cloned here.
ZSH_CUSTOM_PLUGINS="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins"

clone_zsh_plugin() {
    local name="$1" url="$2" dir="$ZSH_CUSTOM_PLUGINS/$1"
    # One of the two files Oh My Zsh knows a plugin by.
    if [ -e "$dir/$name.plugin.zsh" ] || [ -e "$dir/_$name" ]; then
        log "$name is already installed. Skipping."
        return
    fi
    if [ -e "$dir" ]; then
        log "$name is not complete."
        move_aside "$dir"
    fi
    log "Installing $name..."
    clone_into "$dir" "$url"
}
for entry in "${ZSH_PLUGINS[@]}"; do
    attempt "${entry%%|*}" clone_zsh_plugin "${entry%%|*}" "${entry#*|}"
done

# Turn the plugins on in .zshrc, in the order of the list, after those that are
# there already. When all of them are there, the line stays as it is. One that
# has been taken off the list since is not turned off.
enabled_zsh_plugins() {
    sed -n 's/^plugins=(\([^)]*\)).*/\1/p' ~/.zshrc
}
enable_zsh_plugins() {
    local enabled plugin missing=0
    local wanted=("${ZSH_PLUGINS[@]%%|*}") present=() line=()
    need "$HOME/.zshrc"
    log "Configuring Zsh plugins in .zshrc..."
    read -ra present <<< "$(enabled_zsh_plugins)"
    for plugin in "${wanted[@]}"; do
        [[ " ${present[*]} " == *" $plugin "* ]] || missing=1
    done
    if [ "$missing" -eq 1 ]; then
        for plugin in "${present[@]}"; do
            [[ " ${wanted[*]} " == *" $plugin "* ]] || line+=("$plugin")
        done
        line+=("${wanted[@]}")
        sed -i --follow-symlinks "s/^plugins=([^)]*)/plugins=(${line[*]})/" ~/.zshrc
    fi

    # The sed only knows a plugins= line that is not spread over several, so
    # verify the result instead of trusting it. A mention in a comment does not
    # count, which is why this does not grep the whole file.
    enabled="$(enabled_zsh_plugins)"
    for plugin in "${ZSH_PLUGINS[@]%%|*}"; do
        if [[ " $enabled " == *" $plugin "* ]]; then
            log "$plugin is enabled in .zshrc."
        else
            failed "$plugin in .zshrc - add it to the plugins=(...) line by hand"
        fi
    done
}
attempt "the Zsh plugins in .zshrc" enable_zsh_plugins

# -----------------------------------------------------------------------------
# Configure atuin as the Ctrl-R shell history
# -----------------------------------------------------------------------------
# atuin (installed above) replaces the Ctrl-R history search with a search over
# a SQLite database that also records the working directory, the exit code and
# the duration of every command. The database matters beyond the extra columns:
# ~/.zsh_history is one file that every shell appends to, so parallel herdr
# panes overwrite each other's history. atuin does not have that problem.
#
# Sync is opt-in and stays off unless "atuin register" is run - nothing here
# contacts a server, and the database never leaves the machine.
configure_atuin() {
    step "Configure atuin as the Ctrl-R shell history"
    need atuin
    log "Configuring atuin..."

    # The config is only written when there is none, so later hand edits
    # survive a re-run. history_filter is the reason not to skip it: sooner or
    # later there is a credential on the command line, and a filtered command
    # is never recorded in the first place. The patterns cover the ways that is
    # done with curl, gh, claude and most others: in a header, in a variable
    # set before the command or exported, and as an option. atuin itself also
    # knows the look of the tokens of GitHub, AWS and some more.
    ATUIN_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/atuin"
    if [ ! -s "$ATUIN_CONFIG_DIR/config.toml" ]; then
        mkdir -p "$ATUIN_CONFIG_DIR"
        replace_file "$ATUIN_CONFIG_DIR/config.toml" << 'EOF'
# Search below the prompt rather than taking over the screen.
inline_height = 20
style = "compact"
search_mode = "fuzzy"

# Enter runs the selected command; Tab puts it on the prompt to edit first.
enter_accept = true

# Commands matching these are never written to the history database.
history_filter = [
  '(?i)^\s*(curl|xh) .*(token|key|secret|password|authorization)',
  '(?i)^\s*(export\s+)?(\w+=\S*\s+)*\w*(token|key|secret|password)\w*=\S',
  '(?i)\s--?(with-)?(token|password|secret|api-key)\b',
]
EOF
        log "  Wrote $ATUIN_CONFIG_DIR/config.toml."
    else
        log "  $ATUIN_CONFIG_DIR/config.toml already exists. Keeping it."
    fi

    # Imported before the shells load atuin, so the existing
    # history is already searchable the first time Ctrl-R is pressed. Only on
    # the first run: a history without timestamps would be added a second time.
    if [ -n "${ATUIN_DB_PATH:-}" ] || grep -qs '^[[:space:]]*db_path' "$ATUIN_CONFIG_DIR/config.toml"; then
        log "  atuin has a database of your own - not importing into it."
    elif [ -e "${XDG_DATA_HOME:-$HOME/.local/share}/atuin/history.db" ]; then
        log "  The atuin database already exists - not importing again."
    else
        import_history "${XDG_DATA_HOME:-$HOME/.local/share}/atuin"
    fi

    atuin --version
}

# Imports the histories of Zsh and Bash into a new database for atuin, in a
# temporary folder of its DIRECTORY, and moves that in when both are in it. So
# one that broke off leaves nothing that the next run would take for complete.
# A subshell with a trap, as clone_into in common.sh.
#
# "atuin import auto" is deliberately not used - it picks the importer from
# $SHELL, which is whatever shell this script was started from, and the chsh
# above has just made that stale.
import_history() (
    dir="$1"
    mkdir -p "$dir"
    stage="$(mktemp -d "$dir/.import.dev-workstation.XXXXXX")"
    trap 'rm -rf "$stage"' EXIT
    trap 'exit 130' INT
    for shell_name in zsh bash; do
        if [ -s "$HOME/.${shell_name}_history" ]; then
            log "  Importing the $shell_name history..."
            XDG_DATA_HOME="$stage" atuin import "$shell_name"
        fi
    done
    # The database last: it is what the next run looks for.
    for file in history.db-wal history.db-shm history.db; do
        if [ -e "$stage/atuin/$file" ]; then
            mv "$stage/atuin/$file" "$dir/$file"
        fi
    done
)
attempt "atuin" configure_atuin

# -----------------------------------------------------------------------------
# Set up the shells
# -----------------------------------------------------------------------------
# Everything they need is in config/shell, with the reasons; common.sh's
# install_shell_config copies it and has the shells read it. That includes what
# setup-01-devtools.sh installs: a line for a program that is not there yet
# does nothing.
#
# zoxide learns the directories that are actually visited: "z herdr" jumps to
# the best match, "zi" asks. cd is left alone. direnv loads the variables of a
# project from its .envrc, but only after "direnv allow", so a repository
# cloned from anywhere cannot change the environment behind one's back.
step "Set up the shells"
attempt "the settings of the shells" install_shell_config "$SETUP_DIR"

# -----------------------------------------------------------------------------
# Install Nerd Fonts
# -----------------------------------------------------------------------------
# The font of the terminal, and the icons for programs with another font. Which
# files, and why, is in lists.sh. update-all.sh offers new releases.
step "Install Nerd Fonts"
install_nerd_fonts

# -----------------------------------------------------------------------------
# Install the fd and bat shims
# -----------------------------------------------------------------------------
# Both binaries are renamed in the Ubuntu packages - fd ships as fdfind and bat
# as batcat, in each case to keep clear of an unrelated package that already
# owned the short name - while the tooling that drives them (LazyVim, fzf
# previews, the documentation of either project) looks for the short name. So
# each gets a symlink under ~/.local/bin, which config/shell/env.sh puts on
# PATH.
#
# bat itself is the syntax-highlighting, git-aware pager cat never was. It is
# deliberately NOT aliased over cat: only interactive zsh would see such an
# alias, so a script piping cat and a prompt running it would behave
# differently, and that is a poor trade for six saved keystrokes.
step "Install the fd and bat shims"
link_shim() {
    local name="$1" target="$2"
    if [ -e "$HOME/.local/bin/$name" ]; then
        log "$name shim already present. Skipping."
        return
    fi
    need "$target"
    log "Linking $target as $name in ~/.local/bin..."
    mkdir -p "$HOME/.local/bin"
    ln -s "$(command -v "$target")" "$HOME/.local/bin/$name"
}
attempt "the fd command" link_shim fd fdfind
attempt "the bat command" link_shim bat batcat

# -----------------------------------------------------------------------------
# Download the tldr pages
# -----------------------------------------------------------------------------
# tldr (tealdeer, from the package list above) comes without its pages and only
# prints an error until they are there. update-all.sh keeps them current.
step "Download the tldr pages"
attempt "the tldr pages - tldr --update" tldr --update

# -----------------------------------------------------------------------------
# Install the VMware guest tools or the hardware drivers
# -----------------------------------------------------------------------------
# What is worth installing depends on what the machine is. In a VMware virtual
# machine it is open-vm-tools-desktop, which adapts the resolution to the
# window and shares the clipboard with the host. ubuntu-drivers (an Ubuntu-only
# tool) only makes sense on bare metal. systemd-detect-virt exits non-zero on
# bare metal, hence the || true; it prints "none" then, and nothing only when
# it failed.
install_drivers() {
    step "Install the VMware guest tools or the hardware drivers"
    local VIRT
    VIRT="$(systemd-detect-virt || true)"
    case "$VIRT" in
        vmware)
            log "VMware virtual machine detected - installing open-vm-tools-desktop..."
            sudo apt install -y open-vm-tools-desktop
            ;;
        none)
            log "Bare metal detected - installing recommended proprietary drivers..."
            install_recommended_drivers
            # btop for the graphics card - per-process GPU and VRAM use. Here
            # rather than in the package list above because it needs a real GPU
            # to report on: in a VM it opens on an empty screen.
            sudo apt install -y nvtop
            ;;
        "")
            echo "systemd-detect-virt does not say what this machine is." >&2
            return 1
            ;;
        *)
            log "Virtual machine detected ($VIRT). Nothing hardware-specific to install."
            ;;
    esac
}

# ubuntu-drivers ends with 0 whatever happened, so what it did has to be read
# from what it leaves: the list of the packages it installed, or a sentence
# when there was nothing to do. An "E:" of apt counts as well, because it goes
# on installing for some computers after it has written the list.
install_recommended_drivers() {
    local list="$TMP_DIR/drivers" output="$TMP_DIR/drivers.log"
    rm -f "$list"
    sudo ubuntu-drivers install --package-list "$list" 2>&1 | tee "$output"
    if grep -q '^E:' "$output" || {
        ! grep -q '[^[:space:]]' "$list" 2> /dev/null &&
            ! grep -q 'All the available drivers are already installed' "$output"
    }; then
        failed "the hardware drivers - sudo ubuntu-drivers install"
    fi
}
attempt "the VMware guest tools or hardware drivers" install_drivers

# -----------------------------------------------------------------------------
# Remove the Firefox snap (opt-in only)
# -----------------------------------------------------------------------------
# Ubuntu Desktop ships Firefox as a snap. Google Chrome is installed by
# setup-01-devtools.sh, so the snap is redundant - but removing it deletes the
# profile, so it only happens when explicitly requested:
#   REMOVE_FIREFOX_SNAP=1 ./setup-00-packages.sh
remove_firefox() {
    local snaps
    step "Remove the Firefox snap (opt-in only)"
    if [ "${REMOVE_FIREFOX_SNAP:-0}" != "1" ]; then
        log "Keeping the Firefox snap (set REMOVE_FIREFOX_SNAP=1 to remove it)."
        return
    fi
    # All of them: "snap list firefox" fails without it as with a broken snapd.
    snaps="$(snap list)"
    if grep -q '^firefox ' <<< "$snaps"; then
        log "Removing the Firefox snap..."
        sudo snap remove --purge firefox
    else
        log "The Firefox snap is not installed."
    fi
}
attempt "removing the Firefox snap" remove_firefox

offer_reboot
