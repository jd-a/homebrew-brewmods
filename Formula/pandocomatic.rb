class Pandocomatic < Formula
  desc "Automate the use of pandoc"
  homepage "https://heerdebeer.org/Software/markdown/pandocomatic/"
  url "https://rubygems.org/downloads/pandocomatic-2.2.1.gem"
  sha256 "8e9896d4e774a86f691e95719d0484558c2c57a4d5bcc043f40434b684d71814"
  license "GPL-3.0-or-later"

  depends_on "pandoc"
  depends_on "ruby"

  resource "logger" do
    url "https://rubygems.org/downloads/logger-1.7.0.gem"
    sha256 "196edec7cc44b66cfb40f9755ce11b392f21f7967696af15d274dde7edff0203"
  end

  resource "optimist" do
    url "https://rubygems.org/downloads/optimist-3.2.1.gem"
    sha256 "8cf8a0fd69f3aa24ab48885d3a666717c27bc3d9edd6e976e18b9d771e72e34e"
  end

  resource "csv" do
    url "https://rubygems.org/downloads/csv-3.4.0.gem"
    sha256 "b5f6653536dc787c8c8b9fe10ca6b8b9d2a8382ff93ee147662b3a085c7a21b2"
  end

  resource "paru" do
    url "https://rubygems.org/downloads/paru-1.5.2.gem"
    sha256 "132591eb8cc4f25fa0d2e3dcb9479cfe9c20664118a1f537a52178f1c9bc9329"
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
