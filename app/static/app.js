// Campux Retail storefront — talks to the same API whether the container runs on
// your laptop, App Service, or AKS. No server state; the cart lives in Postgres,
// keyed by a cookie the browser already holds.
const money = (cents) => "$" + (cents / 100).toFixed(2);
const api = (path, opts) =>
  fetch(path, { credentials: "same-origin", ...opts }).then((r) => {
    if (!r.ok) throw new Error(r.status);
    return r.json();
  });

async function loadCatalogue() {
  const products = await api("/api/products");
  const grid = document.getElementById("catalogue");
  grid.innerHTML = products
    .map(
      (p) => `
    <article class="card">
      ${p.badge ? `<span class="badge">${p.badge}</span>` : ""}
      <h3>${p.name}</h3>
      <p>${p.blurb}</p>
      <div class="price">${money(p.price_cents)}</div>
      <button class="add-btn" data-id="${p.id}">Add to cart</button>
    </article>`
    )
    .join("");
  grid.querySelectorAll(".add-btn").forEach((b) =>
    b.addEventListener("click", () => addToCart(+b.dataset.id))
  );
}

function renderCart(cart) {
  const count = cart.items.reduce((n, i) => n + i.qty, 0);
  document.getElementById("cart-count").textContent = count;
  document.getElementById("cart-total").textContent = money(cart.total_cents);
  const lines = document.getElementById("cart-lines");
  lines.innerHTML = cart.items.length
    ? cart.items
        .map(
          (i) => `
      <div class="line">
        <span>${i.name} &times;${i.qty}</span>
        <span>${money(i.price_cents * i.qty)}
          <button class="rm" data-id="${i.id}" aria-label="Remove">remove</button>
        </span>
      </div>`
        )
        .join("")
    : `<p class="cart-empty">Your cart is empty.</p>`;
  lines.querySelectorAll(".rm").forEach((b) =>
    b.addEventListener("click", () => removeFromCart(+b.dataset.id))
  );
}

async function refreshCart() {
  renderCart(await api("/api/cart"));
}
async function addToCart(id) {
  renderCart(
    await api("/api/cart/items", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ product_id: id, qty: 1 }),
    })
  );
  openCart();
}
async function removeFromCart(id) {
  renderCart(await api("/api/cart/items/" + id, { method: "DELETE" }));
}

function openCart() {
  document.getElementById("cart").hidden = false;
  document.getElementById("scrim").hidden = false;
}
function closeCart() {
  document.getElementById("cart").hidden = true;
  document.getElementById("scrim").hidden = true;
}

document.getElementById("cart-toggle").addEventListener("click", openCart);
document.getElementById("cart-close").addEventListener("click", closeCart);
document.getElementById("scrim").addEventListener("click", closeCart);

document.getElementById("checkout-form").addEventListener("submit", async (e) => {
  e.preventDefault();
  const email = document.getElementById("email").value;
  const msg = document.getElementById("order-msg");
  try {
    const order = await api("/api/checkout", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email }),
    });
    msg.textContent = `Order #${order.order_id} placed — ${money(order.total_cents)}. Thank you.`;
    msg.hidden = false;
    await refreshCart();
  } catch {
    msg.textContent = "Could not place the order. Is the cart empty?";
    msg.hidden = false;
  }
});

loadCatalogue();
refreshCart();
