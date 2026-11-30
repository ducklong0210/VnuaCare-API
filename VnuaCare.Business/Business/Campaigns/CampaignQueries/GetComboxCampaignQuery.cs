/**
 * Nghiệp vụ lấy danh sách Đợt khám sức khỏe dạng danh mục chọn (Combobox / Dropdown)
 * Hỗ trợ lưu bộ nhớ đệm Cache.
 */

using MediatR;
using Microsoft.EntityFrameworkCore;
using VnuaCare.Business.Business.Services;
using VnuaCare.Data.Systems.DataContext;
using VnuaCare.Shared.Enums;

namespace VnuaCare.Business.Business.Campaigns.CampaignQueries;

/// <summary>
/// Query lấy danh sách Đợt khám sức khỏe phục vụ hiển thị combobox / dropdown trên giao diện
/// </summary>
public class GetComboxCampaignQuery : IRequest<List<CampaignSelectModel>>
{
    public int? Year { get; set; }
    public string? Status { get; set; }

    public GetComboxCampaignQuery(int? year = null, string? status = null)
    {
        Year = year;
        Status = status;
    }

    public class Handler : IRequestHandler<GetComboxCampaignQuery, List<CampaignSelectModel>>
    {
        private readonly VnuaCareReadDataContext _dataContext;
        private readonly ICacheService _cacheService;

        public Handler(VnuaCareReadDataContext dataContext, ICacheService cacheService)
        {
            _dataContext = dataContext;
            _cacheService = cacheService;
        }

        public async Task<List<CampaignSelectModel>> Handle(GetComboxCampaignQuery request, CancellationToken cancellationToken)
        {
            // Dùng chung 1 khóa Cache chuẩn CampaignConstant.BuildCacheKey() để khi Thêm/Sửa/Xóa đợt khám xóa cache ngay lập tức
            string cacheKey = CampaignConstant.BuildCacheKey();

            var allCampaigns = await _cacheService.GetOrCreate<List<CampaignSelectModel>>(cacheKey, async () =>
            {
                return await _dataContext.VcCheckupCampaigns.AsNoTracking()
                    .OrderByDescending(x => x.Year)
                    .ThenByDescending(x => x.StartDate)
                    .Select(x => new CampaignSelectModel
                    {
                        CampaignId = x.CampaignId,
                        CampaignName = x.CampaignName,
                        CampaignCode = x.CampaignCode,
                        Year = x.Year,
                        StartDate = x.StartDate,
                        EndDate = x.EndDate,
                        HospitalPartner = x.HospitalPartner,
                        Status = x.Status
                    })
                    .ToListAsync(cancellationToken);
            }) ?? new List<CampaignSelectModel>();

            IEnumerable<CampaignSelectModel> filtered = allCampaigns;

            if (request.Year.HasValue && request.Year.Value > 0)
            {
                filtered = filtered.Where(x => x.Year == request.Year.Value);
            }

            if (!string.IsNullOrWhiteSpace(request.Status))
            {
                var status = request.Status.Trim().ToUpperInvariant();
                filtered = filtered.Where(x => string.Equals(x.Status, status, StringComparison.OrdinalIgnoreCase));
            }

            return filtered.ToList();
        }
    }
}
