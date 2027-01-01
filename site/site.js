// The split on the front page. Whole rupees; any remainder is your own,
// so the parts always add up to the bill.
{
  const $ = (id) => document.getElementById(id);
  const money = (n) => '₹' + n.toLocaleString('en-IN');
  const draw = () => {
    const bill = +$('bill').value;
    const people = +$('people').value;
    const each = Math.floor(bill / people);
    const mine = bill - each * (people - 1);
    $('billOut').textContent = money(bill);
    $('peopleOut').textContent = people;
    $('mine').textContent = money(mine);
    $('owed').textContent = money(bill - mine);
    $('bar').replaceChildren(
      ...Array.from({ length: people }, () => document.createElement('i')),
    );
  };
  $('bill').addEventListener('input', draw);
  $('people').addEventListener('input', draw);
  draw();
}
