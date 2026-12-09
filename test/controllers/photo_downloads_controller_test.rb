require "test_helper"

class PhotoDownloadsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  RAW = "https://images.unsplash.com/photo-1642489121896-0b4166552ae4?ixid=M3w0MTUxNjB8MHwxfGFsbHwzMHx8&ixlib=rb-4.1.0".freeze

  setup do
    entry = Nibble::Records::Entry.new(collection: "photos", locale: Nibble.config.default_locale.code)
    Nibble::Lifecycle.call(entry, :create, { "title" => "Tea in the garden", "unsplash_id" => "fRb4CT1yi3U", "image_raw" => RAW },
      actor: Nibble::Principal.system)
    @photo = Nibble::Records::Entry.where(collection: "photos").order(:id).last
    Nibble::Lifecycle.call(@photo, :publish, {}, actor: Nibble::Principal.system)
  end

  test "a download sends the visitor to the file and tells Unsplash, so it counts on the photo there" do
    assert_enqueued_with(job: UnsplashDownloadJob, args: [ "fRb4CT1yi3U", "M3w0MTUxNjB8MHwxfGFsbHwzMHx8" ]) do
      get "/photography/fRb4CT1yi3U/download"
    end
    assert_redirected_to "#{RAW}&dl=mahfuz-shaikh-fRb4CT1yi3U-unsplash.jpg"
  end

  test "only my published photos can be downloaded through the site's key" do
    assert_no_enqueued_jobs(only: UnsplashDownloadJob) do
      get "/photography/SomeoneElse1/download"
      assert_response :not_found

      Nibble::Lifecycle.call(@photo.reload, :unpublish, {}, actor: Nibble::Principal.system)
      assert_not @photo.reload.live?
      get "/photography/fRb4CT1yi3U/download"
      assert_response :not_found
    end
  end
end
