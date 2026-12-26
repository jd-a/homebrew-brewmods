class Pandocomatic < Formula
  desc "Automate the use of pandoc"
  homepage "https://heerdebeer.org/Software/markdown/pandocomatic/"
  url "https://rubygems.org/downloads/pandocomatic-2.2.1.gem"
  sha256 "<PANDOCOMATIC_SHA256>"
  license "GPL-3.0-or-later"

  depends_on "pandoc"
  depends_on "ruby"

  resource "logger" do
    url "https://rubygems.org/downloads/logger-1.7.0.gem"
    sha256 "196edec7cc44b66cfb40f9755ce11b392f21f7967696af15d274dde7edff0203"
  end

  resource "optimist" do
    url "https://rubygems.org/downloads/optimist-3.2.1.gem"
    sha256 "<OPTIMIST_SHA256>"
  end

  resource "csv" do
    url "https://rubygems.org/downloads/csv-3.4.0.gem"
    sha256 "<CSV_SHA256>"
  end

  resource "paru" do
    url "https://rubygems.org/downloads/paru-1.5.2.gem"
    sha256 "<PARU_SHA256>"
  end

  deny_network_access!

  def install
    ENV["GEM_HOME"] = libexec

    resources.each do |r|
      system "gem", "install", r.cached_download,
             "--no-document", "--install-dir", libexec,
             "--ignore-dependencies"
    end

    system "gem", "install", cached_download,
           "--no-document", "--install-dir", libexec,
           "--ignore-dependencies"

    (bin/"pandocomatic").write_env_script libexec/"bin/pandocomatic",
                                        GEM_HOME: ENV["GEM_HOME"]
  end

  test do
    (testpath/"test.md").write <<~MARKDOWN
      # Homebrew

      A package manager for humans. Cats should take a look at Tigerbrew.
    MARKDOWN
    expected_html = <<~HTML
      <h1 id="homebrew">Homebrew</h1>
      <p>A package manager for humans. Cats should take a look at
      Tigerbrew.</p>
    HTML
    system bin/"pandocomatic", "-i", "test.md", "-o", "test.html"
    assert_equal expected_html, (testpath/"test.html").read
  end
end
