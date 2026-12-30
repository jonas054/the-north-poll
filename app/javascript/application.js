import Rails from "@rails/ujs"
import * as ActiveStorage from "@rails/activestorage"
import Turbolinks from "turbolinks"

Rails.start()
ActiveStorage.start()
Turbolinks.start()

document.addEventListener("change", (event) => {
  event.target.closest("form.vote-filters")?.requestSubmit()
})
