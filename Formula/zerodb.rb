class Zerodb < Formula
  desc "Local database with tables, files, vector search and agent memory"
  homepage "https://ainative.studio"
  url "https://files.pythonhosted.org/packages/4b/98/a76a6a7391107f03afa2f7d49d348d4079a3d719c12511e707b06a7df263/zerodb_local-0.3.4.tar.gz"
  sha256 "5187159fe25c4937b70199dc800414a2f06fbe5435b3464a847cab0bb464a4ea"
  license "MIT"

  depends_on "python@3.13"

  livecheck do
    url :stable
    regex(/zerodb[._-]local[._-]v?(\d+(?:\.\d+)+)\.tar\.gz/i)
  end

  on_macos do
    # PyTorch, which vector search needs, is no longer published for Intel Macs.
    depends_on arch: :arm64
  end

  # The versions this release was checked with.
  CONSTRAINTS = <<~EOS.freeze
    annotated-doc==0.0.7
    annotated-types==0.9.0
    anyio==4.17.0
    certifi==2026.11.20
    charset-normalizer==3.5.3
    click==8.5.1
    cloudpickle==3.1.3
    croniter==8.0.1
    dbos==3.9.0
    faiss-cpu==1.16.1
    fastapi==0.170.4
    filelock==4.7.0
    fsspec==2026.9.0
    greenlet==3.5.6
    h11==0.16.0
    hf-xet==1.8.2
    httpcore2==2.18.4
    httpcore==1.0.9
    httptools==0.9.0
    httpx2==2.18.4
    httpx==0.29.0
    huggingface_hub==2.8.0
    idna==3.22
    Jinja2==3.1.6
    joblib==1.6.0
    kernels==0.19.3
    markdown-it-py==4.4.0
    MarkupSafe==3.0.4
    mdurl==0.1.2
    mpmath==1.3.0
    narwhals==2.31.0
    networkx==3.7
    numpy==2.6.0
    opentelemetry-api==1.46.2
    packaging==26.4
    psycopg-binary==3.3.11
    psycopg==3.3.11
    pydantic==2.14.4
    pydantic_core==2.50.5
    Pygments==2.21.1
    python-dateutil==4.0.0
    python-dotenv==1.2.5
    python-multipart==0.0.37
    PyYAML==6.0.5
    regex==2026.12.32
    requests==2.34.2
    rich==15.0.0
    safetensors==0.8.0
    scikit-learn==1.10.0
    scipy==1.18.1
    sentence-transformers==6.3.0
    setuptools==84.2.1
    shellingham==1.5.4
    SQLAlchemy==2.1.10
    starlette==1.11.2
    sympy==1.14.0
    tenacity==9.2.1
    threadpoolctl==3.8.0
    tokenizers==0.23.3
    tomlkit==0.15.3
    torch==2.16.0
    tqdm==4.70.2
    transformers==5.27.1
    truststore==0.10.5
    typer==0.31.1
    typing-inspection==0.4.5
    typing_extensions==4.16.0
    tzdata==2026.6
    urllib3==2.8.1
    uvicorn==0.58.0
    uvloop==0.24.0
    watchfiles==1.3.0
    websockets==17.4
  EOS

  def install
    (libexec/"constraints.txt").write CONSTRAINTS
    # Not "zerodb": the zerodb-cli package from PyPI installs that command.
    (bin/"zerodb-local").write <<~SH
      #!/bin/bash
      exec "#{opt_libexec}/venv/bin/zerodb" "$@"
    SH
  end

  # Runs after Homebrew has rewritten library paths. Doing it earlier makes
  # Homebrew try to edit PyTorch's prebuilt libraries, which can fail.
  def post_install
    venv = libexec/"venv"
    rm_r(venv) if venv.exist?
    system formula_opt_bin("python@3.13")/"python3.13", "-m", "venv", venv

    pip = [venv/"bin/python", "-m", "pip", "install", "--no-cache-dir", "--disable-pip-version-check",
           "--constraint", libexec/"constraints.txt"]
    # Without this, Linux gets several gigabytes of graphics card libraries.
    system(*pip, "--index-url", "https://download.pytorch.org/whl/cpu", "torch") if OS.linux?
    system(*pip, "zerodb-local[lite]==#{version}")
  end

  service do
    run [opt_bin/"zerodb-local", "serve"]
    keep_alive true
    log_path var/"log/zerodb.log"
    error_log_path var/"log/zerodb.log"
  end

  def caveats
    <<~EOS
      Start ZeroDB:
        zerodb-local serve
      Or keep it running in the background:
        brew services start zerodb

      It listens on http://localhost:8000 and keeps its data in ~/.zerodb/data.
      Vector search downloads a model the first time, so it needs the internet.
    EOS
  end

  test do
    port = free_port
    pid = spawn bin/"zerodb-local", "serve", "--port", port.to_s, "--data-dir", testpath/"data"
    sleep 15
    post = "curl -sf -X POST -H 'Content-Type: application/json'"
    url = "http://127.0.0.1:#{port}/v1/projects"
    project = JSON.parse(shell_output("#{post} #{url} -d '{\"name\":\"test\"}'"))
    tables = "#{url}/#{project["id"]}/database/tables"
    table = '{"table_name":"people","schema":{"name":"text"}}'
    shell_output("#{post} #{tables} -d '#{table}'")
    shell_output("#{post} #{tables}/people/insert -d '{\"rows\":[{\"name\":\"Ada\"}]}'")
    assert_match "Ada", shell_output("#{post} #{tables}/people/query -d '{}'")
    system libexec/"venv/bin/python", "-c", "import faiss, sentence_transformers"
  ensure
    if pid
      Process.kill("TERM", pid)
      Process.wait(pid)
    end
  end
end
