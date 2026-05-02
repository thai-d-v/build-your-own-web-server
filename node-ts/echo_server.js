import * as net from "net";
function newConnection(socket) {
    console.log('new connection', socket.remoteAddress, socket.remotePort);
    socket.on('end', () => {
        // FIN receiced. Close the connection automatically.
        console.log('EOF.');
    });
    socket.on('data', (data) => {
        console.log('data:', data);
        socket.write(data); // echo back data.
        // actively closed the connection if the data contains 'q'
        if (data.includes('q')) {
            console.log('closing.');
            socket.end(); // this will send FIN and close the connection.
        }
    });
}
let server = net.createServer();
server.on('error', (err) => { throw err; });
server.on('connection', newConnection);
server.listen({ host: '127.0.0.1', port: 1234 });
//# sourceMappingURL=echo_server.js.map