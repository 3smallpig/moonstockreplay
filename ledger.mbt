///|
priv struct Pipeline {
  by_due : Map[Int32, Int64]
  orders : Array[Purchase]
  mut in_transit : Int64
}

///|
fn Pipeline::new() -> Pipeline {
  { by_due: Map([]), orders: [], in_transit: 0L, }
}

///|
fn Pipeline::receive(self : Pipeline, period : Int32) -> Int64 {
  match self.by_due.get(period) {
    None => 0L
    Some(quantity) => {
      self.by_due.remove(period)
      self.in_transit -= quantity
      quantity
    }
  }
}

///|
fn Pipeline::schedule(
  self : Pipeline,
  purchase : Purchase,
  path : String,
) -> Unit raise ReplayError {
  let total = checked_add(self.in_transit, purchase.quantity, path)
  let due = purchase.due
  // A due-period bucket is a subset of total pipeline, already checked above.
  self.by_due[due] = self.by_due.get(due).unwrap_or(0L) + purchase.quantity
  self.orders.push(purchase)
  self.in_transit = total
}

///|
fn Pipeline::pending(self : Pipeline, horizon : Int32) -> Array[Purchase] {
  let orders = []
  for order in self.orders {
    if order.due > horizon {
      orders.push(order)
    }
  }
  orders
}

///|
priv struct Waiting {
  queue : Array[OpenRequest]
  allocations : Array[Backfill]
  mut first : Int32
  mut owed : Int64
}

///|
fn Waiting::new() -> Waiting {
  { queue: [], allocations: [], first: 0, owed: 0L, }
}

///|
fn Waiting::enqueue(
  self : Waiting,
  period : Int32,
  quantity : Int64,
  path : String,
) -> Unit raise ReplayError {
  if quantity != 0L {
    self.owed = checked_add(self.owed, quantity, path)
    self.queue.push({ requested: period, quantity, })
  }
}

///|
fn Waiting::fulfill(self : Waiting, period : Int32, stock : Int64) -> Int64 {
  let mut remaining = stock
  while remaining > 0L && self.first < self.queue.length() {
    let request = self.queue[self.first]
    let quantity = min_i64(request.quantity, remaining)
    self.allocations.push({
      requested: request.requested,
      shipped: period,
      quantity,
    })
    remaining -= quantity
    self.owed -= quantity
    if quantity == request.quantity {
      self.first += 1
    } else {
      self.queue[self.first] = {
        requested: request.requested,
        quantity: request.quantity - quantity,
      }
    }
  }
  stock - remaining
}

///|
fn Waiting::open_requests(self : Waiting) -> Array[OpenRequest] {
  let remaining = []
  for i in self.first..<self.queue.length() {
    remaining.push(self.queue[i])
  }
  remaining
}
