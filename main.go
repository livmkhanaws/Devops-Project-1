package main

import (
	"fmt"
	"net/http"
)

func main() {

	http.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		fmt.Fprintln(w, "Home page working")
	})

	http.HandleFunc("/courses", func(w http.ResponseWriter, r *http.Request) {
		fmt.Fprintln(w, "Courses page working ✅")
	})

	fmt.Println("Server started at http://localhost:8080")
	err := http.ListenAndServe(":8080", nil)
	if err != nil {
		fmt.Println("Server error:", err)
	}
}