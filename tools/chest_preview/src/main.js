for (const card of document.querySelectorAll('.card')) {
  const buttons = card.querySelectorAll('button.pose');
  const image = card.querySelector('img');
  const kind = card.dataset.kind;
  buttons.forEach((button, index) => {
    button.addEventListener('click', () => {
      const pose = index === 0 ? 'Closed' : 'Open';
      image.src = `../../assets/props/chests/ForestChest_${kind}_${pose}.png`;
      buttons.forEach((item) => item.classList.toggle('active', item === button));
    });
  });
}
