# Tells Unsplash that one of its photos was downloaded from this site, as its API guidelines ask of every app.
class UnsplashDownloadJob < ApplicationJob
  queue_as :default
  discard_on Nibble::Outbound::Refused, Nibble::Outbound::Failed

  def perform(unsplash_id, ixid = nil)
    path = "/photos/#{unsplash_id}/download"
    path += "?ixid=#{CGI.escape(ixid)}" if ixid.present?
    response = Nibble::Outbound::Connection.find("unsplash").request(:get, path, purpose: "photo-download")
    Rails.logger.warn("Unsplash answered #{response.status} for #{path}") unless response.ok?
  end
end
