#!/usr/bin/env ruby
# frozen_string_literal: true
require 'ffi/libfuse'
require 'open3'

# ---------------------------------------------------------------------
# Minimal CoAP client
# ---------------------------------------------------------------------
class CoAPShellClient
  def initialize(base_uri)
    @base_uri = base_uri.chomp('/')
  end

  def get(path)
    uri = "#{@base_uri}#{path}"
    out, err, st = Open3.capture3('coap-client-gnutls', '-m', 'get', uri)
    raise "GET failed: #{err}" unless st.success?
    out.strip + "\n"
  end

  def discover
    uri = "#{@base_uri}/.well-known/core"
    out, err, st = Open3.capture3('coap-client-gnutls', '-m', 'get', uri)
    raise "Discovery failed: #{err}" unless st.success?
    parse(out)
  end

  private

  def parse(txt)
    txt.split(',')
       .map { |e| e[/<([^>]+)>/, 1] }
       .compact
       .map { |r| r.start_with?('/') ? r : "/#{r}" }
  end
end

# ---------------------------------------------------------------------
# Filesystem over CoAP using Ruby adapter
# ---------------------------------------------------------------------
class TakagiFS
  include FFI::Libfuse::Adapter::Ruby
  include FFI::Libfuse::Adapter::Fuse2Compat

  def initialize(uri)
    @uri = uri
    @client = CoAPShellClient.new(uri)
    @resources = @client.discover
    warn "[Takagi-FUSE] Discovered resources: #{@resources.inspect}"
  rescue => e
    warn "[Takagi-FUSE] Discovery failed: #{e.message}"
    @resources = []
  end

  # FUSE callbacks using Ruby adapter interface

  def getattr(path, stat, *_args)
    if path == '/' || directory?(path)
      stat.directory(mode: 0o755)
    elsif file?(path)
      # Use a reasonable default size - actual size will be determined on read
      # This avoids making a CoAP request for every getattr call
      stat.file(mode: 0o644, size: 4096)
    else
      raise Errno::ENOENT
    end
  rescue => e
    warn "[Takagi-FUSE] getattr error for #{path}: #{e.message}"
    raise Errno::EIO
  end

  def readdir(path, *_args)
    entries(path).each { |name| yield name }
  rescue => e
    warn "[Takagi-FUSE] readdir error for #{path}: #{e.message}"
    raise Errno::EIO
  end

  def read(path, *_args)
    @client.get(path)
  rescue => e
    warn "[Takagi-FUSE] read error for #{path}: #{e.message}"
    raise Errno::EIO
  end

  private

  def entries(path)
    prefix = path == '/' ? '' : path
    depth = prefix.count('/') + 1
    @resources.select { |r| r.start_with?("#{prefix}/") }
              .map { |r| r.split('/')[depth] }
              .compact.uniq
  end

  def directory?(path)
    path == '/' || @resources.any? { |r| r.start_with?("#{path}/") }
  end

  def file?(path)
    @resources.include?(path)
  end
end

# ---------------------------------------------------------------------
# Entrypoint
# ---------------------------------------------------------------------
if __FILE__ == $0
  uri = ARGV[0] || 'coap://localhost:5683'
  mountp = ARGV[1] || 'mnt/takagi'

  unless system('which coap-client-gnutls > /dev/null')
    abort('coap-client not found (sudo apt install libcoap2-bin)')
  end

  puts "[Takagi-FUSE] Mounting #{uri} → #{mountp}"

  # fuse_main blocks until unmount
  exit(FFI::Libfuse.fuse_main(operations: TakagiFS.new(uri)))
end
