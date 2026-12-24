#!/usr/bin/env ruby
# frozen_string_literal: true

# Prints the highest TestFlight build number App Store Connect has for an app
# (0 when the app has no builds). Uses only the Ruby standard library so it runs
# on a stock macOS runner.
#
# Usage: asc_latest_build_number.rb <bundle-id> <path-to-AuthKey.p8>
# Env:   ASC_KEY_ID, ASC_ISSUER_ID
#
# Never prints the key, the token, or response bodies other than Apple's error
# titles.

require "base64"
require "json"
require "net/http"
require "openssl"
require "uri"

API = "https://api.appstoreconnect.apple.com"

def fail!(message)
  warn "asc_latest_build_number: #{message}"
  exit 1
end

def b64url(bytes)
  Base64.urlsafe_encode64(bytes, padding: false)
end

# ES256 JWT. OpenSSL returns an ASN.1 DER signature; JWT wants raw R || S.
def make_token(key_id:, issuer_id:, pem:, now: Time.now.to_i)
  key = OpenSSL::PKey.read(pem)
  header = { alg: "ES256", kid: key_id, typ: "JWT" }
  payload = { iss: issuer_id, iat: now, exp: now + 600, aud: "appstoreconnect-v1" }
  signing_input = "#{b64url(header.to_json)}.#{b64url(payload.to_json)}"
  der = key.sign(OpenSSL::Digest::SHA256.new, signing_input)
  raw = OpenSSL::ASN1.decode(der).value.map { |int| int.value.to_s(2).rjust(32, "\0") }.join
  "#{signing_input}.#{b64url(raw)}"
end

def get_json(path, params, token)
  uri = URI("#{API}#{path}")
  uri.query = URI.encode_www_form(params)
  request = Net::HTTP::Get.new(uri)
  request["Authorization"] = "Bearer #{token}"
  response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 15, read_timeout: 30) do |http|
    http.request(request)
  end
  unless response.is_a?(Net::HTTPSuccess)
    errors = begin
      Array(JSON.parse(response.body.to_s)["errors"])
    rescue JSON::ParserError, TypeError
      []
    end
    titles = errors.map { |e| e["title"] }.compact.join("; ")
    fail!("App Store Connect returned HTTP #{response.code} for #{path}#{titles.empty? ? '' : " (#{titles})"}")
  end
  JSON.parse(response.body.to_s.empty? ? "{}" : response.body)
rescue JSON::ParserError
  fail!("App Store Connect returned a non-JSON response for #{path}")
rescue SocketError, Timeout::Error, SystemCallError, OpenSSL::SSL::SSLError, EOFError, Net::HTTPBadResponse => e
  fail!("could not reach App Store Connect (#{e.class})")
end

def latest_build_number(bundle_id:, token:)
  apps = get_json("/v1/apps", { "filter[bundleId]" => bundle_id, "fields[apps]" => "bundleId" }, token)
  app = Array(apps["data"]).first
  fail!("no app with bundle ID #{bundle_id} in App Store Connect; create the app record first") unless app

  builds = get_json(
    "/v1/builds",
    { "filter[app]" => app["id"], "fields[builds]" => "version", "sort" => "-uploadedDate", "limit" => "200" },
    token
  )
  versions = Array(builds["data"]).map { |b| b.dig("attributes", "version").to_s }
  return 0 if versions.empty?

  numbers = versions.select { |v| v.match?(/\A\d+\z/) }.map(&:to_i)
  fail!("found #{versions.size} builds but none have an integer build number") if numbers.empty?
  numbers.max
end

if $PROGRAM_NAME == __FILE__
  bundle_id, key_path = ARGV
  fail!("usage: asc_latest_build_number.rb <bundle-id> <path-to-AuthKey.p8>") unless bundle_id && key_path
  key_id = ENV["ASC_KEY_ID"].to_s
  issuer_id = ENV["ASC_ISSUER_ID"].to_s
  fail!("ASC_KEY_ID and ASC_ISSUER_ID must be set") if key_id.empty? || issuer_id.empty?
  fail!("key file not found") unless File.file?(key_path)

  token = begin
    make_token(key_id: key_id, issuer_id: issuer_id, pem: File.read(key_path))
  rescue OpenSSL::PKey::PKeyError
    fail!("could not read the API key; check ASC_KEY_P8_BASE64 holds a base64-encoded .p8")
  end
  puts latest_build_number(bundle_id: bundle_id, token: token)
end
