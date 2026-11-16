import '@vaadin/tooltip/src/vaadin-tooltip.js';
import '@vaadin/polymer-legacy-adapter/style-modules.js';
import '@vaadin/button/src/vaadin-button.js';
import '@vaadin/login/src/vaadin-login-form.js';
import 'Frontend/generated/jar-resources/disableOnClickFunctions.js';
import '@vaadin/vertical-layout/src/vaadin-vertical-layout.js';
import '@vaadin/common-frontend/ConnectionIndicator.js';
import '@vaadin/vaadin-lumo-styles/color-global.js';
import '@vaadin/vaadin-lumo-styles/typography-global.js';
import '@vaadin/vaadin-lumo-styles/sizing.js';
import '@vaadin/vaadin-lumo-styles/spacing.js';
import '@vaadin/vaadin-lumo-styles/style.js';
import '@vaadin/vaadin-lumo-styles/vaadin-iconset.js';
import 'Frontend/generated/jar-resources/ReactRouterOutletElement.tsx';

const loadOnDemand = (key) => {
  const pending = [];
  if (key === 'ee571f4e8d934666d824461951e059b1a9d59eee7c5d7bbba1bbf7a12ab04c88') {
    pending.push(import('./chunks/chunk-63d187ba9505704079785bce54fe7139fdc86183bca147bcbaabe0f09771d8b0.js'));
  }
  if (key === '3982155c4ea33c43a0530f7c752faa0d0f14b5c80938bd9dc3f5e8994c153485') {
    pending.push(import('./chunks/chunk-d19d44f5bc714a9d0f47be6472413ae0211b749528a52685c9eac1e457bbbb92.js'));
  }
  if (key === '42231736f0cae8e46f7afa83901eaf700eefd14a27eb681319e26ec5ad8dc3eb') {
    pending.push(import('./chunks/chunk-63d187ba9505704079785bce54fe7139fdc86183bca147bcbaabe0f09771d8b0.js'));
  }
  if (key === 'f6d304da4e7cf0466073872a448b3b778c85fb1c750e31aec2597e217655889d') {
    pending.push(import('./chunks/chunk-54abba073be2bbada169eb96fdc9cefb398d3b406e42294ee22478c104773033.js'));
  }
  if (key === '48cf9917762f8afbc10cd2a3229f610293f5765f7ff5f435c4cf490cda7dc7f5') {
    pending.push(import('./chunks/chunk-2b85016f1cabb717e4158dae3c8677ae41f9291654ee67baa2145b62651a1f1d.js'));
  }
  if (key === '8d8be19dc7e92fc97186612b7e1334025c53c3f97a1e658d881b414d34cf8cb5') {
    pending.push(import('./chunks/chunk-7d15b9f8ebd78371ca3b2a59360e6e43d4027605314fdfe081c07a12e93cae72.js'));
  }
  if (key === 'cb1666bd40e099de977554fe249fc286b1e1586b736322cb6db0b051a29c6204') {
    pending.push(import('./chunks/chunk-11444da4c7e525ef0422dda7082b7af271b64921b17c6c029b29afba70dedb01.js'));
  }
  if (key === '0745692cc8a7ff517ec123576ffc3565de147f63767cbe53cbc4227c46565504') {
    pending.push(import('./chunks/chunk-79ed762e478dad24da347f621baaf0dba95cb59a89fb0e92d2e4a10e2911b960.js'));
  }
  if (key === 'b9b32a8f3464466482d54d810cc79e349f7718ad0b96c3cdf6860331449b3f75') {
    pending.push(import('./chunks/chunk-79ed762e478dad24da347f621baaf0dba95cb59a89fb0e92d2e4a10e2911b960.js'));
  }
  if (key === 'e8a00aeba223c07a5060747ee98d82aee60af0a8610e4a5e08389c9df94c7e6f') {
    pending.push(import('./chunks/chunk-54eac627b7f3b12f469204da88f7968158eb043e1ecac475806017d619517f8c.js'));
  }
  if (key === '0ada09b57f7d2f33b4b42b9233d0febf26cc2c78db3c02a4d01d8ede9875b14e') {
    pending.push(import('./chunks/chunk-0094e876003e2d97739a3d2ad92078f5b27afa842cbfeb2727f505b69eb2ee9a.js'));
  }
  return Promise.all(pending);
}

window.Vaadin = window.Vaadin || {};
window.Vaadin.Flow = window.Vaadin.Flow || {};
window.Vaadin.Flow.loadOnDemand = loadOnDemand;
window.Vaadin.Flow.resetFocus = () => {
 let ae=document.activeElement;
 while(ae&&ae.shadowRoot) ae = ae.shadowRoot.activeElement;
 return !ae || ae.blur() || ae.focus() || true;
}