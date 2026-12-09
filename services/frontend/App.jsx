import React, {useEffect, useState} from "react";
import {createRoot} from "react-dom/client";

function Inventory() {
  const [items, setItems] = useState([]);
  const [message, setMessage] = useState("");
  const [busy, setBusy] = useState(false);
  async function refresh() {
    const response = await fetch("/api/inventory");
    if (!response.ok) throw Error("Inventory is unavailable.");
    setItems(await response.json());
  }
  useEffect(() => { refresh().catch(e => setMessage(e.message)); }, []);
  async function order(sku) {
    setBusy(true);
    const key = "pending-order-" + sku;
    try {
      let id = sessionStorage.getItem(key);
      if (!id) {
        id = crypto.randomUUID();
        sessionStorage.setItem(key, id);
      }
      const response = await fetch("/api/orders", {
        method: "POST", headers: {"Content-Type": "application/json"},
        body: JSON.stringify({id, sku, quantity: 1})
      });
      if (!response.ok) throw Error("Order could not be confirmed.");
      sessionStorage.removeItem(key);
      setMessage("Order confirmed for " + sku + ".");
      await refresh();
    } catch (e) { setMessage(e.message); }
    finally { setBusy(false); }
  }
  return <main><h1>Inventory</h1><table><thead><tr><th>Item</th><th>Available</th><th>Order</th></tr></thead>
    <tbody>{items.map(item => <tr key={item.sku}><td>{item.sku}</td><td>{item.available}</td>
      <td><button disabled={busy || !item.available} onClick={() => order(item.sku)}>Order one</button></td></tr>)}</tbody></table>
    <p role="status">{message}</p></main>;
}
createRoot(document.querySelector("#root")).render(<Inventory/>);
