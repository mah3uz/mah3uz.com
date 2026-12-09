# A photo's Download button. Unsplash counts a download only when the app that served it says so, so the call is made
# here, with the site's key, and the visitor goes straight on to the file whether or not Unsplash answers.
class PhotoDownloadsController < ApplicationController
  # Each download is one call against the Unsplash app's hourly allowance, which the photo tasks share.
  rate_limit to: 10, within: 1.minute

  def show
    photo = Nibble::Records::Entry.live.where(collection: "photos")
      .find_by("json_extract(data, '$.unsplash_id') = ?", params[:unsplash_id])
    raw = photo&.data.to_h["image_raw"].to_s
    return head :not_found unless raw.start_with?("https://images.unsplash.com/")

    UnsplashDownloadJob.perform_later(params[:unsplash_id], URI(raw).query.to_s[/(?:\A|&)ixid=([^&]+)/, 1])
    redirect_to "#{raw}&dl=mahfuz-shaikh-#{params[:unsplash_id]}-unsplash.jpg", allow_other_host: true
  end
end
