import axios from "axios"

const isLocal = ["localhost", "127.0.0.1"].includes(
    window.location.hostname
)

const instance = axios.create({
    baseURL: isLocal
        ? "http://localhost:8000/api"
        : "/api"
})

export default instance