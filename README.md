# Takagi-FUSE

A FUSE filesystem that exposes CoAP resources as files, allowing you to browse and read CoAP endpoints like a regular directory structure.

## What is it?

Takagi-FUSE bridges CoAP (Constrained Application Protocol) servers and your local filesystem. It discovers available resources on a CoAP server and mounts them as a read-only filesystem, making IoT/embedded device data accessible through standard file operations.

## Requirements

- Ruby (with bundler)
- `libcoap2-bin` package (for `coap-client-gnutls`)
- FUSE support on your system

```bash
# Install CoAP client
sudo apt install libcoap2-bin

# Install Ruby dependencies
bundle install
```

## Usage

```bash
./takagi_fuse.rb [COAP_URI] [MOUNT_POINT]
```

### Examples

```bash
# Mount default CoAP server (localhost:5683) to default location (mnt/takagi)
./takagi_fuse.rb

# Mount specific CoAP server
./takagi_fuse.rb coap://192.168.1.100:5683 ./my_mount

# Read CoAP resources as files
cat mnt/takagi/temperature
cat mnt/takagi/sensors/humidity
```

## How it works

1. Connects to the CoAP server and performs resource discovery via `/.well-known/core`
2. Creates a virtual directory structure based on discovered resource paths
3. When you read a file, it performs a CoAP GET request and returns the response
4. All operations are read-only

## Unmounting

```bash
fusermount -u mnt/takagi
```

Or press Ctrl+C if running in foreground.

## License

MIT