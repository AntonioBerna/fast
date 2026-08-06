# fast

## :brain: Why?

fast is a C command-line tool that runs an internet speed test using [Netflix fast.com](https://fast.com) written in less than 1k lines of code:

```bash
$ loc
--------------------------------------------------------------------------------
 Language             Files        Lines        Blank      Comment         Code
--------------------------------------------------------------------------------
 C                        1          801           85            0          716
 Markdown                 1           73           21            0           52
 Makefile                 1           30            6            0           24
--------------------------------------------------------------------------------
 Total                    3          904          112            0          792
--------------------------------------------------------------------------------
```

It measures your download speed by discovering test endpoints and fetching data from them.

The goal is to offer a simple, lightweight alternative for checking connection performance.

## :movie_camera: Demo

https://github.com/user-attachments/assets/84f0af1b-b337-46d6-a516-af4f7af4fbb1

## :rocket: Get Started

### :zap: How to install

To install fast, you can use the following commands:

```bash
# Clone the repository
git clone https://github.com/AntonioBerna/fast.git

# Change directory
cd fast/

# Build and install
sudo make install
```

### :wastebasket: How to uninstall

To uninstall fast, you can use the following command:

```bash
# Uninstall
sudo make uninstall
```

### :rocket: Your first speed test

After the installation, you can run the following command:

```bash
fast --help
```

which will give us the following output:

```bash
$ fast --help
Usage
  fast
  fast > file

Options can be combined when compatible.

Options
  --upload, -u   Measure upload speed in addition to download speed
  --json         JSON output on stdout
  --progress     Emit progress events on stderr
  --verbose      Include latency and server location information in human-readable output
  --help, -h     Show this help
```
