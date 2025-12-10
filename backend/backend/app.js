const http = require("http");

const PORT = 80;

const server = http.createServer((req, res) => {
  res.writeHead(200, { "Content-Type": "application/json" });
  res.end(
    JSON.stringify({
      message: "Hola desde el BACKEND 2025 (AWS + Docker + ASG + ALB)",
      path: req.url,
      timestamp: new Date().toISOString(),
    })
  );
});

server.listen(PORT, () => {
  console.log(`Backend escuchando en puerto ${PORT}`);
});
