# Create a virtual machine

From nothing to a fresh, backed-up Linux in VMware Workstation, ready for the setup scripts. Back to the [overview](../README.md).

> [!NOTE]
> **This guide assumes Windows 11 on the host,** the computer that runs the virtual machine. So the commands for the host are for PowerShell, and the paths are those of Windows. On a Linux host, the steps in VMware Workstation are much the same, but use your own paths and tools for the backup.

## 1. Download what you need

| What | Where |
|------|-------|
| VMware Workstation Pro | [Broadcom's download instructions](https://knowledge.broadcom.com/external/article/368667/download-and-license-vmware-desktop-hyp.html). It is free, but needs a Broadcom account |
| Ubuntu 26.04 LTS Desktop | [ubuntu.com/download/desktop](https://ubuntu.com/download/desktop), the Intel or AMD 64-bit image |
| or Debian 13 | [debian.org/download](https://www.debian.org/download), the amd64 network installer |
| 7-Zip | [7-zip.org](https://www.7-zip.org/), for the backup |

### Check the image

Compare the checksum of the ISO file before you use it. That shows whether the download is complete and unchanged. With the name of your file, in PowerShell on Windows:

```powershell
Get-FileHash -Algorithm SHA256 "$HOME\Downloads\ubuntu-26.04.1-desktop-amd64.iso"
```

Or in a terminal on Linux:

```bash
sha256sum ~/Downloads/ubuntu-26.04.1-desktop-amd64.iso
```

The result must be the same as the one next to the file name in the publisher's list; upper and lower case make no difference:

- Ubuntu: [releases.ubuntu.com/26.04/SHA256SUMS](https://releases.ubuntu.com/26.04/SHA256SUMS)
- Debian: [cdimage.debian.org, SHA256SUMS](https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/SHA256SUMS)

If it differs, delete the file and download it again.

## 2. Create the virtual machine

The screenshots show VMware Workstation Pro 26H1 on Windows 11 and an Ubuntu machine with 12 cores, 32 GB of memory and a disk of up to 1 TB. Adapt these numbers to your computer.

Choose **File** > **New Virtual Machine** and go through the wizard:

| 1. Choose **Custom (advanced)**. | 2. Keep the newest **hardware compatibility**. |
|---|---|
| ![New Virtual Machine Wizard with Custom selected](screenshots/vm/screenshot_00_wizard_custom.png) | ![Hardware compatibility set to Workstation 25H2 or later](screenshots/vm/screenshot_01_hardware_compatibility.png) |
| 3. Choose to **install the operating system later**. Otherwise VMware may run its own automatic installation. | 4. Choose **Linux** and **Ubuntu 64-bit**, or for Debian the newest **Debian 64-bit** entry. |
| ![I will install the operating system later selected](screenshots/vm/screenshot_02_install_os_later.png) | ![Guest operating system Linux, version Ubuntu 64-bit](screenshots/vm/screenshot_03_guest_os.png) |
| 5. Pick a **name** and a **location** with enough free space, ideally on an SSD. | 6. Set the **processors**: one processor with several cores. Leave some for Windows. |
| ![Virtual machine name and location](screenshots/vm/screenshot_04_vm_name_and_location.png) | ![One processor with 12 cores](screenshots/vm/screenshot_05_processors.png) |
| 7. Set the **memory**. 16 GB is comfortable, more helps with large Docker containers. Leave enough for Windows. | 8. Keep **NAT** for the network. |
| ![Memory set to 32768 MB](screenshots/vm/screenshot_06_memory.png) | ![Network type NAT selected](screenshots/vm/screenshot_07_network_nat.png) |
| 9. Keep the recommended **I/O controller**. | 10. Choose **NVMe** as the disk type. |
| ![I/O controller LSI Logic selected](screenshots/vm/screenshot_08_io_controller.png) | ![Virtual disk type NVMe selected](screenshots/vm/screenshot_09_disk_type_nvme.png) |
| 11. **Create a new virtual disk**. | 12. Set the **size** and store the disk as a **single file**. It starts small and grows with its content, so be generous. |
| ![Create a new virtual disk selected](screenshots/vm/screenshot_10_create_virtual_disk.png) | ![Maximum disk size 1024 GB, stored as a single file](screenshots/vm/screenshot_11_disk_capacity.png) |
| 13. Keep the name of the **disk file**. | 14. Check the summary and click **Customize Hardware**. |
| ![Name of the disk file](screenshots/vm/screenshot_12_disk_file.png) | ![Summary of the virtual machine settings](screenshots/vm/screenshot_13_summary.png) |

**Customize Hardware** opens a window with all devices:

| 15. Optional: select the **Sound Card** and click **Remove** if you don't need sound. | 16. Under **Display**, turn on **Accelerate 3D graphics**. Then click **Close** and **Finish**. |
|---|---|
| ![Hardware window with the sound card selected](screenshots/vm/screenshot_14_remove_sound_card.png) | ![Display settings with Accelerate 3D graphics turned on](screenshots/vm/screenshot_15_display_3d_graphics.png) |

The virtual machine now exists, but has no system yet. Open **VM** > **Settings** to connect the installer:

| 17. Under **Hardware** > **CD/DVD**, choose **Use ISO image file** and select the ISO you downloaded. **Connect at power on** has to be on. | 18. Under **Options** > **Advanced**, make sure the firmware type is **UEFI**. |
|---|---|
| ![CD/DVD drive with the Ubuntu ISO image selected](screenshots/vm/screenshot_16_iso_image.png) | ![Advanced options with the firmware type UEFI selected](screenshots/vm/screenshot_17_firmware_uefi.png) |

Click **OK**.

## 3. Install the operating system

Power on the virtual machine. It starts from the ISO image. Click into the window to use the mouse and keyboard in it; `Ctrl+Alt` releases them.

"Erase disk" and "use entire disk" below refer to the virtual disk only. Your Windows files are not touched.

### Ubuntu 26.04 LTS

Choose **Try or Install Ubuntu** in the boot menu. The installer asks for the following, and suggests sensible answers for everything not listed here:

1. **Language and keyboard:** English is what the setup scripts use for the interface. Choose the layout of your keyboard.
2. **Network:** use the wired connection.
3. **Type of installation:** **Install Ubuntu**, then **Interactive installation**.
4. **Applications:** the **Default selection** is enough, since the setup scripts install the rest.
5. **Third-party software:** I turn off both options, because a virtual machine needs none of these drivers, and Chrome brings its own codecs for videos. That is only my preference: choose what you like, the setup scripts work either way.
6. **Disk setup:** **Erase disk and install Ubuntu**. The scripts work with and without encryption. It protects your keys and logins in the virtual disk and in its backups; if you turn it on, keep the passphrase safe.
7. **Your account:** choose a name for the computer, a user name and a password. This user gets `sudo` rights.
8. **Time zone:** choose yours, check the summary and click **Install**.

Restart when it is done. When asked to remove the installation medium, press `Enter`.

### Debian 13 (Trixie)

Choose **Graphical install** in the boot menu. Accept the suggestions except for the following:

1. **Language, location and keyboard:** choose yours.
2. **Root password:** **leave it empty.** Only then does Debian install `sudo` and give your user the right to use it, which the setup scripts need.
3. **Your account:** choose a user name and a password.
4. **Partitioning:** **Guided - use entire disk**, then **All files in one partition**. Finish and confirm writing the changes with **Yes**, because **No** is preselected.
5. **Package manager:** choose a mirror near you and leave the proxy empty.
6. **Software selection:** **Debian desktop environment**, **GNOME** and **standard system utilities**.

Restart when it is done.

### Check the result

Log in once and make sure that the desktop appears and the internet connection works. If the installer starts again instead, open **VM** > **Settings** > **CD/DVD** and turn off **Connect at power on**.

## 4. Back up the fresh installation

Do this **before** you run the setup scripts. If anything goes wrong with them, you return to this point in a few minutes instead of installing the system again.

I recommend an archive rather than VMware's snapshots. With a snapshot, the virtual disk is spread over several files, which costs performance. It also lives in the folder of the virtual machine, so it is lost together with it.

1. Shut the virtual machine down from within Linux. Don't suspend it.
2. Close its tab in VMware Workstation, so that no file is in use.
3. In Windows, right-click the folder of the virtual machine and choose **7-Zip** > **Add to archive**. Or run this in PowerShell, with your own paths:

   ```powershell
   & "C:\Program Files\7-Zip\7z.exe" a -mx=1 "D:\Backup\ubuntu-2604-fresh.7z" "C:\VMware\NZ-UBUNTU-2604"
   ```

   `-mx=1` is the fastest compression level. The archive only holds what the disk really uses, not its maximum size.
4. Check the archive:

   ```powershell
   & "C:\Program Files\7-Zip\7z.exe" t "D:\Backup\ubuntu-2604-fresh.7z"
   ```

Keep the archive on another drive if you can.

### Back up the finished setup

When the setup scripts are done and everything works, a second backup saves you from repeating them. Another one before a big update saves you from a bad surprise.

> [!WARNING]
> From now on, the virtual machine holds your SSH keys and logins. Whoever gets the archive can use those that no passphrase protects. So give the archive a password, or keep it on an encrypted drive.

Shut the virtual machine down and close its tab, as above. Then run this in PowerShell, with your own paths. It creates the archive and checks it:

```powershell
$archive = "D:\Backup\ubuntu-2604-$(Get-Date -Format 'yyyy-MM-dd-HHmm').7z"
& "C:\Program Files\7-Zip\7z.exe" a -mx=1 -p -mhe=on $archive "C:\VMware\NZ-UBUNTU-2604"
& "C:\Program Files\7-Zip\7z.exe" t $archive
```

- **Each archive gets a name of its own,** with the date and time, such as `ubuntu-2604-2026-12-31-1830.7z`. With the same name, 7-Zip would change the earlier backup.
- `-p` asks for a password, and the check asks for it again. `-mhe=on` also hides the names of the files.

Keep the password somewhere else than in this virtual machine. Without it, the backup is lost.

### Back up regularly

Claude Code and Codex run without a sandbox here, because [the virtual machine is the protection layer](setup.md#what-the-agents-may-do). That only helps if there is a recent state to go back to. So repeat the backup of the finished setup regularly, for example once a week, and before you let an agent do something big on its own.

Everything since the last backup is lost when you go back, so push your work often. Keep more than one backup, because you may notice some damage late, and keep them outside of the virtual machine and its shared folders.

### Restore the backup

1. Shut the virtual machine down and close its tab.
2. Rename its folder, so that you can still get at your files.
3. Extract the archive to the original location.
4. Open the `.vmx` file in VMware Workstation. If it asks, choose **I Moved It**, which keeps the network address of the machine.
5. Once everything works, delete the renamed folder.

## Next step

[Run the setup scripts](setup.md). When they are done, make [a second backup](#back-up-the-finished-setup).
