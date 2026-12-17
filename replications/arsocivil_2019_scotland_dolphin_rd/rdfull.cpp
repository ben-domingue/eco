// Kendall-Pollock robust design (MARK "Robust Design", full closed likelihood or Huggins),
// Markovian / random / no temporary emigration, optional Pledger 2-point mixture per primary.
#include <TMB.hpp>
template<class Type>
Type objective_function<Type>::operator() () {
  DATA_IMATRIX(Y);          // n x J secondaries (0/1)
  DATA_IVECTOR(prim);       // J: primary of each secondary (0-based)
  DATA_IVECTOR(first);      // n: first primary seen (0-based)
  DATA_INTEGER(K);          // number of primaries
  DATA_MATRIX(XS);          // (K-1) x kS
  DATA_MATRIX(Xgpp);        // (K-1) x kgpp   gamma'' (or common gamma under random)
  DATA_MATRIX(Xgp);         // (K-1) x kgp    gamma'
  DATA_INTEGER(move);       // 0 none, 1 random (gamma' = gamma''), 2 markov
  DATA_MATRIX(Xp1);         // J x kp  logit p, mixture 1
  DATA_MATRIX(Xp2);         // J x kp  logit p, mixture 2
  DATA_MATRIX(Xpi);         // K x kpi logit pi (mixture 1 weight)
  DATA_INTEGER(nmix);       // 1 or 2
  DATA_INTEGER(full);       // 1 full likelihood (f0), 0 Huggins
  DATA_INTEGER(lnfact);     // include ln N!/(N-M)! (1) or ln C(N,M) (2)
  PARAMETER_VECTOR(bS); PARAMETER_VECTOR(bgpp); PARAMETER_VECTOR(bgp);
  PARAMETER_VECTOR(bp); PARAMETER_VECTOR(bpi); PARAMETER_VECTOR(lf0);
  int n = Y.rows(), J = Y.cols();
  vector<Type> S = invlogit(vector<Type>(XS * bS));
  vector<Type> gpp(K-1), gp(K-1);
  if (move == 0) { gpp.setZero(); gp.setZero(); }
  else { gpp = invlogit(vector<Type>(Xgpp * bgpp)); gp = (move == 1) ? gpp : invlogit(vector<Type>(Xgp * bgp)); }
  vector<Type> lp1 = Xp1 * bp, lp2 = Xp2 * bp;
  vector<Type> pi(K); if (nmix == 2) pi = invlogit(vector<Type>(Xpi * bpi)); else pi.fill(Type(1));
  // log prob of never seen in primary k for each mixture, and p*
  vector<Type> l0a(K), l0b(K); l0a.setZero(); l0b.setZero();
  for (int s = 0; s < J; s++) { l0a(prim(s)) += log(Type(1) - invlogit(lp1(s))); l0b(prim(s)) += log(Type(1) - invlogit(lp2(s))); }
  vector<Type> pstar(K);
  for (int k = 0; k < K; k++) pstar(k) = Type(1) - (nmix == 2 ? pi(k)*exp(l0a(k)) + (Type(1)-pi(k))*exp(l0b(k)) : exp(l0a(k)));
  Type nll = 0;
  vector<Type> M(K); M.setZero();
  // closed part
  for (int i = 0; i < n; i++) {
    vector<Type> la(K), lb(K); la.setZero(); lb.setZero(); vector<int> seen(K); seen.setZero();
    for (int s = 0; s < J; s++) {
      int k = prim(s); Type pa = invlogit(lp1(s)), pb = invlogit(lp2(s));
      if (Y(i,s) == 1) { la(k) += log(pa); lb(k) += log(pb); seen(k) = 1; }
      else { la(k) += log(Type(1)-pa); lb(k) += log(Type(1)-pb); }
    }
    for (int k = 0; k < K; k++) if (seen(k)) {
      M(k) += 1;
      Type lw = (nmix == 2) ? log(pi(k)*exp(la(k)) + (Type(1)-pi(k))*exp(lb(k))) : la(k);
      nll -= full ? lw : lw - log(pstar(k));
    }
    // open part from first release
    Type ain = 1, aout = 0, adead = 0;
    for (int k = first(i)+1; k < K; k++) {
      Type s = S(k-1);
      Type nin = s * (ain * (Type(1)-gpp(k-1)) + aout * (Type(1)-gp(k-1)));
      Type nout = s * (ain * gpp(k-1) + aout * gp(k-1));
      adead = adead + (Type(1)-s) * (ain + aout);
      if (seen(k)) { ain = nin * pstar(k); aout = 0; adead = 0; nll -= log(ain); ain = 1; }  // rescale
      else { ain = nin * (Type(1)-pstar(k)); aout = nout; }
    }
    nll -= log(ain + aout + adead);
  }
  if (full) for (int k = 0; k < K; k++) {
    Type f0 = exp(lf0(k)), N = M(k) + f0;
    nll -= f0 * log(Type(1) - pstar(k));
    if (lnfact == 1) nll -= lgamma(N + Type(1)) - lgamma(f0 + Type(1));
    if (lnfact == 2) nll -= lgamma(N + Type(1)) - lgamma(f0 + Type(1)) - lgamma(M(k) + Type(1));
  }
  vector<Type> Nhat(K); for (int k = 0; k < K; k++) Nhat(k) = M(k) + (full ? exp(lf0(k)) : M(k)/pstar(k) - M(k));
  ADREPORT(S); ADREPORT(gpp); ADREPORT(gp); ADREPORT(Nhat); ADREPORT(pstar);
  REPORT(M); REPORT(pstar);
  return nll;
}
