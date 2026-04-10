import { useState, useEffect, useMemo } from "react";
import { useParams, Link } from "react-router-dom";
import { base44 } from "@/api/base44Client";
import { ArrowLeft, Loader2, DollarSign, Target, ShoppingBag, TrendingUp, Plus, MessageCircle } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogTrigger } from "@/components/ui/dialog";
import StatCard from "../components/dashboard/StatCard";
import GoalProgressBar from "../components/dashboard/GoalProgressBar";
import SaleForm from "../components/sellers/SaleForm";
import SalesTable from "../components/sellers/SalesTable";
import moment from "moment";
import { cn } from "@/lib/utils";

export default function SellerDetail() {
  const { id } = useParams();
  const [seller, setSeller] = useState(null);
  const [sales, setSales] = useState([]);
  const [goals, setGoals] = useState([]);
  const [loading, setLoading] = useState(true);
  const [dialogOpen, setDialogOpen] = useState(false);

  useEffect(() => {
    async function load() {
      const [sellerData, salesData, goalsData] = await Promise.all([
        base44.entities.Seller.list().then(list => list.find(s => s.id === id)),
        base44.entities.Sale.filter({ seller_id: id }, "-sale_date", 200),
        base44.entities.Goal.filter({ seller_id: id }),
      ]);
      setSeller(sellerData);
      setSales(salesData);
      setGoals(goalsData);
      setLoading(false);
    }
    load();
  }, [id]);

  const currentMonth = moment().format("YYYY-MM");
  const monthlySales = useMemo(
    () => sales.filter(s => s.sale_date?.startsWith(currentMonth) && s.status === "completed"),
    [sales, currentMonth]
  );

  const totalRevenue = monthlySales.reduce((a, s) => a + (s.value || 0), 0);
  const activations = monthlySales.length;
  const goal = goals.find(g => g.month === currentMonth) || { target: seller?.monthly_goal || 50 };
  const commission = totalRevenue * ((seller?.commission_rate || 10) / 100);
  const remaining = Math.max(0, (goal.target || 50) - activations);

  const predictDays = useMemo(() => {
    const dayOfMonth = moment().date();
    if (activations === 0 || dayOfMonth === 0) return null;
    const ratePerDay = activations / dayOfMonth;
    const daysNeeded = remaining / ratePerDay;
    return Math.ceil(daysNeeded);
  }, [activations, remaining]);

  async function handleNewSale(data) {
    await base44.entities.Sale.create({
      ...data,
      seller_id: id,
      seller_name: seller?.name,
    });
    const updated = await base44.entities.Sale.filter({ seller_id: id }, "-sale_date", 200);
    setSales(updated);
    setDialogOpen(false);
  }

  if (loading) {
    return (
      <div className="flex items-center justify-center min-h-[60vh]">
        <Loader2 className="h-8 w-8 animate-spin text-primary" />
      </div>
    );
  }

  if (!seller) {
    return (
      <div className="text-center py-16">
        <p className="text-muted-foreground">Vendedor não encontrado</p>
        <Link to="/sellers" className="text-primary underline mt-2 inline-block">Voltar</Link>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <div className="flex items-center gap-3">
        <Link to="/sellers" className="p-2 rounded-lg hover:bg-muted transition-colors">
          <ArrowLeft className="h-5 w-5" />
        </Link>
        <div className="flex-1">
          <div className="flex items-center gap-3">
            <div className="h-12 w-12 rounded-xl bg-primary/10 flex items-center justify-center text-lg font-bold text-primary">
              {seller.name?.charAt(0)?.toUpperCase()}
            </div>
            <div>
              <h1 className="text-2xl font-heading font-bold">{seller.name}</h1>
              <p className="text-sm text-muted-foreground">{seller.email} · {seller.phone}</p>
            </div>
          </div>
        </div>
        <Dialog open={dialogOpen} onOpenChange={setDialogOpen}>
          <DialogTrigger asChild>
            <Button className="gap-2 rounded-xl">
              <Plus className="h-4 w-4" /> Nova Venda
            </Button>
          </DialogTrigger>
          <DialogContent>
            <DialogHeader>
              <DialogTitle>Registrar Venda</DialogTitle>
            </DialogHeader>
            <SaleForm onSave={handleNewSale} />
          </DialogContent>
        </Dialog>
      </div>

      {/* AI Prediction Alert */}
      {predictDays !== null && remaining > 0 && (
        <div className={cn(
          "rounded-2xl p-4 border flex items-center gap-3",
          predictDays <= 10 ? "bg-green-500/5 border-green-500/20" : "bg-yellow-500/5 border-yellow-500/20"
        )}>
          <TrendingUp className={cn("h-5 w-5", predictDays <= 10 ? "text-green-500" : "text-yellow-500")} />
          <div>
            <p className="text-sm font-medium">
              ⚡ Previsão: Se continuar assim, você bate a meta em {predictDays} dias
            </p>
            <p className="text-xs text-muted-foreground mt-0.5">
              Faltam {remaining} vendas para atingir a meta
            </p>
          </div>
        </div>
      )}

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard title="Vendas no Mês" value={activations} icon={ShoppingBag} />
        <StatCard title="Faturamento" value={`R$ ${totalRevenue.toLocaleString("pt-BR")}`} icon={DollarSign} />
        <StatCard title="Comissão Est." value={`R$ ${commission.toLocaleString("pt-BR")}`} icon={TrendingUp} />
        <StatCard title="Faltam" value={remaining} subtitle="para a meta" icon={Target} />
      </div>

      <div className="bg-card rounded-2xl border p-5">
        <GoalProgressBar label="Meta Mensal" current={activations} target={goal.target || 50} />
      </div>

      <div className="bg-card rounded-2xl border p-5">
        <h3 className="font-heading font-semibold text-lg mb-4">Histórico de Vendas</h3>
        <SalesTable sales={sales} />
      </div>
    </div>
  );
}
